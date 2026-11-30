// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// <sched.h> CPU-affinity subset for Windows. cpu_set_t holds up to 1024 logical CPUs; the Win32
// calls cover the first 64 (one processor group), which is what a single workstation uses.
#pragma once
#include "winport_prelude.h"
#include "winport_win32.h"
#include <string.h>

#define CPU_SETSIZE 1024
typedef struct { unsigned long long bits[CPU_SETSIZE / 64]; } cpu_set_t;

#define CPU_ZERO(set) memset((set), 0, sizeof(cpu_set_t))
#define CPU_SET(cpu, set) ((set)->bits[(cpu) / 64] |= (1ull << ((cpu) % 64)))
#define CPU_CLR(cpu, set) ((set)->bits[(cpu) / 64] &= ~(1ull << ((cpu) % 64)))
#define CPU_ISSET(cpu, set) (((set)->bits[(cpu) / 64] >> ((cpu) % 64)) & 1ull)

inline int winport_cpu_count(const cpu_set_t* s)
{
    int n = 0;
    for (int i = 0; i < CPU_SETSIZE / 64; ++i) n += static_cast<int>(__popcnt64(s->bits[i]));
    return n;
}
inline int winport_cpu_equal(const cpu_set_t* a, const cpu_set_t* b) { return memcmp(a, b, sizeof(cpu_set_t)) == 0; }
inline void winport_cpu_and(cpu_set_t* d, const cpu_set_t* a, const cpu_set_t* b)
{ for (int i = 0; i < CPU_SETSIZE / 64; ++i) d->bits[i] = a->bits[i] & b->bits[i]; }
inline void winport_cpu_or(cpu_set_t* d, const cpu_set_t* a, const cpu_set_t* b)
{ for (int i = 0; i < CPU_SETSIZE / 64; ++i) d->bits[i] = a->bits[i] | b->bits[i]; }
#define CPU_COUNT(set) winport_cpu_count(set)
#define CPU_EQUAL(a, b) winport_cpu_equal((a), (b))
#define CPU_AND(d, a, b) winport_cpu_and((d), (a), (b))
#define CPU_OR(d, a, b) winport_cpu_or((d), (a), (b))

inline int sched_getaffinity(int, size_t, cpu_set_t* set)
{
    DWORD_PTR proc = 0, sys = 0;
    if (!::GetProcessAffinityMask(::GetCurrentProcess(), &proc, &sys)) return -1;
    CPU_ZERO(set);
    set->bits[0] = (unsigned long long)proc;
    return 0;
}
inline int sched_setaffinity(int, size_t, const cpu_set_t* set)
{
    return ::SetProcessAffinityMask(::GetCurrentProcess(), (DWORD_PTR)set->bits[0]) ? 0 : -1;
}
inline int sched_yield(void) { ::SwitchToThread(); return 0; }
inline int sched_getcpu(void) { return (int)::GetCurrentProcessorNumber(); }
