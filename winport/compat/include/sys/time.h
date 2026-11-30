// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// <sys/time.h>: struct timeval comes from Winsock (it defines it); gettimeofday + timer macros.
#pragma once
#include "../winport_win32.h"
#include <chrono>

#ifndef _TIMEZONE_DEFINED
struct timezone { int tz_minuteswest; int tz_dsttime; };
#endif

inline int gettimeofday(struct timeval* tv, void*)
{
    using namespace std::chrono;
    const auto us = duration_cast<microseconds>(system_clock::now().time_since_epoch()).count();
    tv->tv_sec = (long)(us / 1000000LL);
    tv->tv_usec = (long)(us % 1000000LL);
    return 0;
}

// Winsock's timeval has 32-bit `long tv_sec`, but localtime() takes time_t*: accept both.
inline struct tm* localtime(const long* t) { const time_t tt = (time_t)*t; return ::localtime(&tt); }

#ifndef timeradd
#define timeradd(a, b, r) do { (r)->tv_sec = (a)->tv_sec + (b)->tv_sec; (r)->tv_usec = (a)->tv_usec + (b)->tv_usec; \
    if ((r)->tv_usec >= 1000000) { ++(r)->tv_sec; (r)->tv_usec -= 1000000; } } while (0)
#define timersub(a, b, r) do { (r)->tv_sec = (a)->tv_sec - (b)->tv_sec; (r)->tv_usec = (a)->tv_usec - (b)->tv_usec; \
    if ((r)->tv_usec < 0) { --(r)->tv_sec; (r)->tv_usec += 1000000; } } while (0)
#endif
