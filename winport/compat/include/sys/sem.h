// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// System V semaphores, the way MoonRay uses them (AffinityMapTable): one semaphore per set, used as a
// cross-process binary lock with SEM_UNDO. Each semaphore is a named Win32 mutex: the OS releases a
// mutex whose owner dies (the SEM_UNDO guarantee). P (sem_op -1) waits, V (sem_op +1) releases; both
// must happen on the same thread, as in MoonRay's scoped locking.
// A Windows named object only goes away with its last handle, so IPC_RMID cannot destroy one. Each key
// has a generation number in shared memory instead: the mutex is "Local\moonray_sem_<id>_<gen>", and
// IPC_RMID moves the key to the next generation, so the next semget creates a fresh semaphore while
// holders of the removed one get EIDRM, as with System V.
#pragma once
#include "ipc.h"
#include "../winport_win32.h"
#include <errno.h>
#include <stdarg.h>
#include <stdio.h>
#include <string.h>
#include <time.h>

#include <memory>
#include <mutex>
#include <unordered_map>

#define SEM_UNDO 0x1000
#define GETVAL 12
#define SETVAL 16
#define GETALL 13
#define SETALL 17
#define GETPID 11
#define GETNCNT 14
#define GETZCNT 15

struct sembuf {
    unsigned short sem_num;
    short sem_op;
    short sem_flg;
};

struct semid_ds {
    struct ipc_perm sem_perm;
    time_t sem_otime;
    time_t sem_ctime;
    unsigned long sem_nsems;
};

namespace winport_sem {

struct Entry {
    volatile LONG* generation = nullptr; // shared by every process using the key
    LONG openedGeneration = -1;          // generation of the mutex below
    std::shared_ptr<void> mutex;         // shared with the threads waiting on it
};

// per-process state; handles stay open for the life of the process, as a System V set outlives its users
inline std::mutex& tableLock() { static std::mutex m; return m; }
inline std::unordered_map<int, Entry>& table() { static std::unordered_map<int, Entry> t; return t; }

// the shared generation of a key, created at 0 by the first process that uses the key
inline volatile LONG* generation(int id)
{
    char nm[64];
    snprintf(nm, sizeof(nm), "Local\\moonray_semgen_%08x", static_cast<unsigned>(id));
    HANDLE h = ::CreateFileMappingA(INVALID_HANDLE_VALUE, nullptr, PAGE_READWRITE, 0, sizeof(LONG), nm);
    if (!h) return nullptr;
    void* view = ::MapViewOfFile(h, FILE_MAP_ALL_ACCESS, 0, 0, sizeof(LONG));
    if (!view) { ::CloseHandle(h); return nullptr; }
    return static_cast<volatile LONG*>(view); // the mapping stays alive through this view
}

inline void mutexName(int id, LONG gen, char* out, size_t n)
{
    snprintf(out, n, "Local\\moonray_sem_%08x_%ld", static_cast<unsigned>(id), static_cast<long>(gen));
}

// the entry of a key with its generation mapped, or nullptr; called with tableLock() held
inline Entry* entry(int id)
{
    Entry& e = table()[id];
    if (!e.generation) e.generation = generation(id);
    return e.generation ? &e : nullptr;
}

// the mutex of the key's current generation (opened if needed); EIDRM if it was removed under us
inline std::shared_ptr<void> current(int id)
{
    std::lock_guard<std::mutex> lock(tableLock());
    Entry* e = entry(id);
    if (!e) { errno = EINVAL; return nullptr; }
    const LONG gen = *e->generation;
    if (e->mutex && e->openedGeneration != gen) { errno = EIDRM; return nullptr; }
    if (!e->mutex) {
        char nm[80];
        mutexName(id, gen, nm, sizeof(nm));
        const HANDLE h = ::OpenMutexA(SYNCHRONIZE | MUTEX_MODIFY_STATE, FALSE, nm);
        if (!h) { errno = EINVAL; return nullptr; }
        e->mutex.reset(h, ::CloseHandle);
        e->openedGeneration = gen;
    }
    return e->mutex;
}

inline int lock(int id, DWORD ms)
{
    const std::shared_ptr<void> h = current(id);
    if (!h) return -1;
    const DWORD r = ::WaitForSingleObject(h.get(), ms);
    if (r == WAIT_OBJECT_0 || r == WAIT_ABANDONED) return 0; // abandoned: its owner died (SEM_UNDO)
    errno = (r == WAIT_TIMEOUT) ? EAGAIN : EINVAL;
    return -1;
}

inline int unlock(int id)
{
    const std::shared_ptr<void> h = current(id);
    if (!h) return -1;
    if (!::ReleaseMutex(h.get())) { errno = EPERM; return -1; }
    return 0;
}

} // namespace winport_sem

inline int semget(key_t key, int, int flags)
{
    const unsigned pid = static_cast<unsigned>(::GetCurrentProcessId());
    const int id = (key == IPC_PRIVATE) ? static_cast<int>(::GetTickCount() ^ (pid << 12)) : static_cast<int>(key);
    if (key == IPC_PRIVATE) flags |= IPC_CREAT | IPC_EXCL;

    std::lock_guard<std::mutex> lock(winport_sem::tableLock());
    winport_sem::Entry* e = winport_sem::entry(id);
    if (!e) { errno = ENOMEM; return -1; }
    const LONG gen = *e->generation;
    char nm[80];
    winport_sem::mutexName(id, gen, nm, sizeof(nm));
    HANDLE h = nullptr;
    if (flags & IPC_CREAT) {
        h = ::CreateMutexA(nullptr, FALSE, nm); // unowned: the value-1 state of a fresh binary lock
        if (!h) { errno = ENOMEM; return -1; }
        if (::GetLastError() == ERROR_ALREADY_EXISTS && (flags & IPC_EXCL)) {
            ::CloseHandle(h);
            errno = EEXIST;
            return -1;
        }
    } else {
        h = ::OpenMutexA(SYNCHRONIZE | MUTEX_MODIFY_STATE, FALSE, nm);
        if (!h) { errno = ENOENT; return -1; }
    }
    e->mutex.reset(h, ::CloseHandle);
    e->openedGeneration = gen;
    return id;
}

inline int semop(int id, struct sembuf* ops, size_t n)
{
    for (size_t i = 0; i < n; ++i) {
        int rc = 0;
        if (ops[i].sem_op < 0) {
            rc = winport_sem::lock(id, (ops[i].sem_flg & IPC_NOWAIT) ? 0 : INFINITE);
        } else if (ops[i].sem_op > 0) {
            rc = winport_sem::unlock(id);
        } else {
            errno = EINVAL; // wait-for-zero is not used
            rc = -1;
        }
        if (rc != 0) return -1;
    }
    return 0;
}

inline int semtimedop(int id, struct sembuf* ops, size_t n, const struct timespec* timeout)
{
    if (!timeout) return semop(id, ops, n);
    const DWORD ms = static_cast<DWORD>(timeout->tv_sec * 1000 + timeout->tv_nsec / 1000000);
    for (size_t i = 0; i < n; ++i) {
        const int rc = (ops[i].sem_op < 0) ? winport_sem::lock(id, ms) : semop(id, &ops[i], 1);
        if (rc != 0) return -1;
    }
    return 0;
}

inline int semctl(int id, int, int cmd, ...)
{
    switch (cmd) {
    case IPC_RMID: {
        std::lock_guard<std::mutex> lock(winport_sem::tableLock());
        winport_sem::Entry* e = winport_sem::entry(id);
        if (!e) { errno = EINVAL; return -1; }
        ::InterlockedIncrement(e->generation); // the next semget creates a fresh semaphore
        e->mutex.reset();
        e->openedGeneration = -1;
        return 0;
    }
    case SETVAL:
        return 0; // a fresh semaphore is already the free binary lock (value 1), the only value set
    case GETVAL: {
        const std::shared_ptr<void> h = winport_sem::current(id);
        if (!h) return -1;
        if (::WaitForSingleObject(h.get(), 0) == WAIT_TIMEOUT) return 0;
        ::ReleaseMutex(h.get());
        return 1;
    }
    case IPC_STAT: {
        va_list args;
        va_start(args, cmd);
        struct semid_ds* buf = va_arg(args, struct semid_ds*);
        va_end(args);
        if (!winport_sem::current(id)) return -1;
        if (buf) {
            memset(buf, 0, sizeof(*buf));
            buf->sem_perm.key = id;
            buf->sem_perm.mode = 0666;
            buf->sem_nsems = 1;
        }
        return 0;
    }
    default:
        errno = EINVAL;
        return -1;
    }
}
