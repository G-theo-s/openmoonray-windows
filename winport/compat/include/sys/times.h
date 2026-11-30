// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
//
// <sys/times.h> for Windows: times() in clock ticks of sysconf(_SC_CLK_TCK) = 100 per second
// (Linux USER_HZ); the return value is the time since boot, the struct holds this process's
// user and system CPU time (children are not tracked).
#pragma once
#include <time.h>
#include "../winport_win32.h"

struct tms {
    clock_t tms_utime;
    clock_t tms_stime;
    clock_t tms_cutime;
    clock_t tms_cstime;
};

inline clock_t times(struct tms* t)
{
    if (t) {
        FILETIME creation, exit, kernel, user;
        *t = {};
        if (::GetProcessTimes(::GetCurrentProcess(), &creation, &exit, &kernel, &user)) {
            // FILETIME counts 100 ns units; one tick is 10 ms
            constexpr unsigned long long fileTimePerTick = 100000ull;
            const auto ticks = [](const FILETIME& f) {
                const unsigned long long t100ns = (static_cast<unsigned long long>(f.dwHighDateTime) << 32) |
                                                  f.dwLowDateTime;
                return static_cast<clock_t>(t100ns / fileTimePerTick);
            };
            t->tms_utime = ticks(user);
            t->tms_stime = ticks(kernel);
        }
    }
    return (clock_t)(::GetTickCount64() / 10ull);
}
