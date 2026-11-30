// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// System V semaphores, the way MoonRay uses them (AffinityMapTable: ONE semaphore per set, used as
// a cross-process binary lock with SEM_UNDO). Backed by a named Win32 mutex "Local\moonray_sem_<id>":
// a mutex is released by the OS if its owner dies (the SEM_UNDO guarantee). P (sem_op -1) = wait,
// V (sem_op +1) = release; acquire and release must happen on the same thread (true for MoonRay's
// scoped lock use). Value/permission queries report a free binary lock.
#pragma once
#include "ipc.h"
#include "../winport_win32.h"
#include <errno.h>
#include <stdio.h>
#include <time.h>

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
inline void name(int id, char* out, size_t n)
{
    snprintf(out, n, "Local\\moonray_sem_%08x", static_cast<unsigned>(id));
}
inline HANDLE open(int id, bool create)
{
    char nm[64];
    name(id, nm, sizeof(nm));
    return create ? ::CreateMutexA(nullptr, FALSE, nm)
                  : ::OpenMutexA(SYNCHRONIZE | MUTEX_MODIFY_STATE, FALSE, nm);
}
inline int wait(int id, DWORD ms)
{
    HANDLE h = open(id, false);
    if (!h) { errno = EINVAL; return -1; }
    const DWORD r = ::WaitForSingleObject(h, ms);
    ::CloseHandle(h);
    if (r == WAIT_OBJECT_0 || r == WAIT_ABANDONED) return 0;
    errno = EAGAIN;
    return -1;
}
} // namespace winport_sem

inline int semget(key_t key, int, int flags)
{
    const unsigned pid = static_cast<unsigned>(::GetCurrentProcessId());
    const int id = (key == IPC_PRIVATE) ? static_cast<int>(::GetTickCount() ^ (pid << 12)) : static_cast<int>(key);
    if (flags & IPC_CREAT) {
        HANDLE h = winport_sem::open(id, true);
        if (!h) { errno = ENOMEM; return -1; }
        if (::GetLastError() == ERROR_ALREADY_EXISTS && (flags & IPC_EXCL)) {
            ::CloseHandle(h);
            errno = EEXIST;
            return -1;
        }
        // Intentionally kept open for the process lifetime so the named mutex persists (like a SysV set).
        return id;
    }
    HANDLE h = winport_sem::open(id, false);
    if (!h) { errno = ENOENT; return -1; }
    ::CloseHandle(h);
    return id;
}

inline int semop(int id, struct sembuf* ops, size_t n)
{
    for (size_t i = 0; i < n; ++i) {
        if (ops[i].sem_op < 0) {
            if (winport_sem::wait(id, (ops[i].sem_flg & IPC_NOWAIT) ? 0 : INFINITE) != 0) return -1;
        } else if (ops[i].sem_op > 0) {
            HANDLE h = winport_sem::open(id, false);
            if (!h) { errno = EINVAL; return -1; }
            ::ReleaseMutex(h);
            ::CloseHandle(h);
        }
    }
    return 0;
}

inline int semtimedop(int id, struct sembuf* ops, size_t n, const struct timespec* timeout)
{
    if (!timeout) return semop(id, ops, n);
    const DWORD ms = static_cast<DWORD>(timeout->tv_sec * 1000 + timeout->tv_nsec / 1000000);
    for (size_t i = 0; i < n; ++i) {
        if (ops[i].sem_op < 0) {
            if (winport_sem::wait(id, ms) != 0) return -1;
        } else if (ops[i].sem_op > 0) {
            return semop(id, &ops[i], 1);
        }
    }
    return 0;
}

inline int semctl(int id, int, int cmd, ...)
{
    switch (cmd) {
    case IPC_RMID: return 0;
    case SETVAL: return 0;
    case GETVAL: return 1;
    case IPC_STAT: return 0;
    default: (void)id; return 0;
    }
}
