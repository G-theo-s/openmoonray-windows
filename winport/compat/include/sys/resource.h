// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
//
// <sys/resource.h> for Windows: getrlimit/setrlimit accept the POSIX resources and report them as
// unlimited; setting one is accepted and has no effect (Windows has no per-process rlimits, and
// crash dumps follow the Windows Error Reporting settings rather than RLIMIT_CORE).
#pragma once

typedef unsigned long long rlim_t;
#define RLIM_INFINITY (~(rlim_t)0)

#define RLIMIT_CPU 0
#define RLIMIT_FSIZE 1
#define RLIMIT_DATA 2
#define RLIMIT_STACK 3
#define RLIMIT_CORE 4
#define RLIMIT_NOFILE 7
#define RLIMIT_AS 9

struct rlimit {
    rlim_t rlim_cur;
    rlim_t rlim_max;
};

inline int getrlimit(int, struct rlimit* limit)
{
    if (!limit) return -1;
    limit->rlim_cur = RLIM_INFINITY;
    limit->rlim_max = RLIM_INFINITY;
    return 0;
}

inline int setrlimit(int, const struct rlimit* limit) { return limit ? 0 : -1; }
