// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// macOS-style sysctlbyname for the keys MoonRay's macOS paths read (Windows shares those paths).
#pragma once
#include "../winport_win32.h"
#include <errno.h>
#include <stdint.h>
#include <string.h>

inline int sysctlbyname(const char* name, void* oldp, size_t* oldlenp, void*, size_t)
{
    if (!name || !oldp || !oldlenp) { errno = EINVAL; return -1; }
    if (strcmp(name, "hw.memsize") == 0 && *oldlenp >= sizeof(int64_t)) {
        MEMORYSTATUSEX ms;
        ms.dwLength = sizeof(ms);
        if (!::GlobalMemoryStatusEx(&ms)) { errno = EIO; return -1; }
        *static_cast<int64_t*>(oldp) = static_cast<int64_t>(ms.ullTotalPhys);
        *oldlenp = sizeof(int64_t);
        return 0;
    }
    if ((strcmp(name, "hw.ncpu") == 0 || strcmp(name, "hw.logicalcpu") == 0) && *oldlenp >= sizeof(int)) {
        *static_cast<int*>(oldp) = static_cast<int>(::GetActiveProcessorCount(ALL_PROCESSOR_GROUPS));
        *oldlenp = sizeof(int);
        return 0;
    }
    errno = ENOENT;
    return -1;
}
