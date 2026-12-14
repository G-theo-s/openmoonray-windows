// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// System V shared memory on Win32 named file mappings, stateless so it works across DLL boundaries:
// the shm id IS the key, and the mapping is named "Local\moonray_shm_<id>", so any process that
// knows the id can attach (as with System V). IPC_PRIVATE allocates a fresh id. The creating
// side keeps its mapping handle open until IPC_RMID or process exit (Windows frees a mapping
// when its last handle/view goes, which also covers crashed processes).
// Windows keeps no record of the size a mapping was created with (only whole pages), so each
// mapping starts with a 64-byte header holding it, for IPC_STAT; shmat returns the address after it.
#pragma once
#include "ipc.h"
#include "../winport_win32.h"
#include <errno.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <time.h>

#include <map>
#include <mutex>

#define SHM_RDONLY 010000
#define SHM_R 0400
#define SHM_W 0200

struct shmid_ds {
    struct ipc_perm shm_perm;
    size_t shm_segsz;
    time_t shm_atime;
    time_t shm_dtime;
    time_t shm_ctime;
    pid_t shm_cpid;
    pid_t shm_lpid;
    unsigned long shm_nattch;
};

namespace winport_shm {
constexpr size_t headerSize = 64; // keeps the data 64-byte aligned
// shmat's failure value, (void*)-1 as in System V
inline void* failed() { return reinterpret_cast<void*>(static_cast<intptr_t>(-1)); }
inline void name(int id, char* out, size_t n)
{
    snprintf(out, n, "Local\\moonray_shm_%08x", static_cast<unsigned>(id));
}
// Handles created in this module keep their segments alive until IPC_RMID.
inline void keep(int id, HANDLE handle)
{
    static std::mutex mutex;
    static std::map<int, HANDLE> handles;
    const std::lock_guard<std::mutex> lock(mutex);
    const auto kept = handles.find(id);
    if (kept != handles.end()) {
        ::CloseHandle(kept->second);
        handles.erase(kept);
    }
    if (handle) handles.emplace(id, handle);
}
// a positive id unique per process and call: 16 bits of process id, 15 bits of counter
inline int freshId()
{
    static volatile LONG counter = 0;
    const unsigned c = static_cast<unsigned>(InterlockedIncrement(&counter));
    const unsigned pid = static_cast<unsigned>(GetCurrentProcessId());
    return static_cast<int>(((pid & 0xffffu) << 15) ^ (c & 0x7fffu) ^ 0x40000000u);
}
} // namespace winport_shm

inline int shmget(key_t key, size_t size, int flags)
{
    char nm[64];
    if (key == IPC_PRIVATE) {
        key = winport_shm::freshId();
        flags |= IPC_CREAT | IPC_EXCL;
    }
    const int id = static_cast<int>(key);
    winport_shm::name(id, nm, sizeof(nm));
    if (!(flags & IPC_CREAT)) {
        HANDLE h = ::OpenFileMappingA(FILE_MAP_READ, FALSE, nm);
        if (!h) { errno = ENOENT; return -1; }
        ::CloseHandle(h);
        return id;
    }
    const unsigned long long sz = (size ? size : 1) + winport_shm::headerSize;
    HANDLE h = ::CreateFileMappingA(INVALID_HANDLE_VALUE, nullptr, PAGE_READWRITE,
                                    static_cast<DWORD>(sz >> 32), static_cast<DWORD>(sz & 0xffffffffull), nm);
    if (!h) { errno = ENOMEM; return -1; }
    const bool existed = ::GetLastError() == ERROR_ALREADY_EXISTS;
    if (existed && (flags & IPC_EXCL)) {
        ::CloseHandle(h);
        errno = EEXIST;
        return -1;
    }
    if (!existed) {
        void* header = ::MapViewOfFile(h, FILE_MAP_WRITE, 0, 0, winport_shm::headerSize);
        if (!header) { ::CloseHandle(h); errno = ENOMEM; return -1; }
        *static_cast<uint64_t*>(header) = size;
        ::UnmapViewOfFile(header);
    }
    winport_shm::keep(id, h);
    return id;
}

inline void* shmat(int id, const void*, int flags)
{
    char nm[64];
    winport_shm::name(id, nm, sizeof(nm));
    const DWORD access = (flags & SHM_RDONLY) ? FILE_MAP_READ : FILE_MAP_ALL_ACCESS;
    HANDLE h = ::OpenFileMappingA(access, FALSE, nm);
    if (!h) { errno = EINVAL; return winport_shm::failed(); }
    void* p = ::MapViewOfFile(h, access, 0, 0, 0);
    ::CloseHandle(h);
    if (!p) { errno = EACCES; return winport_shm::failed(); }
    return static_cast<char*>(p) + winport_shm::headerSize;
}

inline int shmdt(const void* addr)
{
    const void* view = static_cast<const char*>(addr) - winport_shm::headerSize;
    return ::UnmapViewOfFile(view) ? 0 : (errno = EINVAL, -1);
}

inline int shmctl(int id, int cmd, struct shmid_ds* buf)
{
    if (cmd == IPC_RMID) {
        winport_shm::keep(id, nullptr);
        return 0;
    }
    if (cmd == IPC_STAT && buf) {
        void* p = shmat(id, nullptr, SHM_RDONLY);
        if (p == winport_shm::failed()) return -1;
        memset(buf, 0, sizeof(*buf));
        buf->shm_perm.key = id;
        buf->shm_perm.mode = 0666;
        buf->shm_segsz = static_cast<size_t>(
            *reinterpret_cast<const uint64_t*>(static_cast<const char*>(p) - winport_shm::headerSize));
        buf->shm_nattch = 1;
        buf->shm_cpid = 0;
        shmdt(p);
        return 0;
    }
    errno = EINVAL;
    return -1;
}
