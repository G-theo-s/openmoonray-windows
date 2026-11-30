// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// <sys/syscall.h>: Linux raw syscalls do not exist on Windows. Only SYS_gettid is provided (thread
// id, used for logging); any other syscall() returns -1/ENOSYS. NUMA syscalls (mbind/move_pages)
// stay behind the Linux-only branches (see patch 0008).
#pragma once
#include "../winport_win32.h"
#include <errno.h>

#ifndef SYS_gettid
#define SYS_gettid 186
#define __NR_gettid SYS_gettid
#endif

inline long syscall(long number, ...)
{
    if (number == SYS_gettid) return (long)::GetCurrentThreadId();
    errno = ENOSYS;
    return -1;
}
