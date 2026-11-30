// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// <sys/mman.h>: anonymous private mappings (what MoonRay's NumaUtil uses) on VirtualAlloc.
#pragma once
#include "../winport_win32.h"
#include <errno.h>
#include <stddef.h>

#define PROT_NONE 0x0
#define PROT_READ 0x1
#define PROT_WRITE 0x2
#define PROT_EXEC 0x4
#define MAP_SHARED 0x01
#define MAP_PRIVATE 0x02
#define MAP_ANONYMOUS 0x20
#define MAP_ANON MAP_ANONYMOUS
#define MAP_FAILED ((void*)-1)
#define MADV_NORMAL 0
#define MADV_DONTNEED 4

inline void* mmap(void* addr, size_t length, int prot, int flags, int fd, long long)
{
    if (!(flags & MAP_ANONYMOUS) || fd != -1) { errno = ENOTSUP; return MAP_FAILED; }
    const DWORD protect = (prot & PROT_EXEC) ? PAGE_EXECUTE_READWRITE
                        : (prot & PROT_WRITE) ? PAGE_READWRITE
                        : (prot & PROT_READ) ? PAGE_READONLY : PAGE_NOACCESS;
    void* p = ::VirtualAlloc(addr, length, MEM_RESERVE | MEM_COMMIT, protect);
    if (!p) { errno = ENOMEM; return MAP_FAILED; }
    return p;
}

inline int munmap(void* addr, size_t) { return ::VirtualFree(addr, 0, MEM_RELEASE) ? 0 : (errno = EINVAL, -1); }
inline int madvise(void*, size_t, int) { return 0; }
inline int mlock(const void* addr, size_t len) { return ::VirtualLock((LPVOID)addr, len) ? 0 : -1; }
inline int munlock(const void* addr, size_t len) { return ::VirtualUnlock((LPVOID)addr, len) ? 0 : -1; }
