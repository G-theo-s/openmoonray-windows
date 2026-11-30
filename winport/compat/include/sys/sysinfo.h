// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// <sys/sysinfo.h>: struct sysinfo / sysinfo() (memory totals, uptime) and get_nprocs on Win32.
#pragma once
#include "../winport_win32.h"

struct sysinfo {
    long uptime;
    unsigned long long loads[3];
    unsigned long long totalram;
    unsigned long long freeram;
    unsigned long long sharedram;
    unsigned long long bufferram;
    unsigned long long totalswap;
    unsigned long long freeswap;
    unsigned short procs;
    unsigned long long totalhigh;
    unsigned long long freehigh;
    unsigned int mem_unit;
};

inline int sysinfo(struct sysinfo* info)
{
    MEMORYSTATUSEX ms;
    ms.dwLength = sizeof(ms);
    if (!info || !::GlobalMemoryStatusEx(&ms)) return -1;
    *info = {};
    info->uptime = static_cast<long>(::GetTickCount64() / 1000ull);
    info->totalram = ms.ullTotalPhys;
    info->freeram = ms.ullAvailPhys;
    info->totalswap = ms.ullTotalPageFile - ms.ullTotalPhys;
    info->freeswap = ms.ullAvailPageFile > ms.ullAvailPhys ? ms.ullAvailPageFile - ms.ullAvailPhys : 0;
    info->mem_unit = 1;
    return 0;
}

inline int get_nprocs(void) { return (int)::GetActiveProcessorCount(ALL_PROCESSOR_GROUPS); }
inline int get_nprocs_conf(void) { return get_nprocs(); }
