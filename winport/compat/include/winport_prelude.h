// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// Force-included (/FI) into every C/C++ file of the MoonRay build on Windows (never ISPC): the small
// GNU/POSIX definitions that are used everywhere without a header of their own.
#pragma once
#if defined(_WIN32)

#include <stddef.h>
#include <stdint.h>
#include <string.h>

#ifndef _SSIZE_T_DEFINED
#define _SSIZE_T_DEFINED
typedef intptr_t ssize_t;
#endif

typedef int pid_t;
typedef unsigned int uid_t;
typedef unsigned int gid_t;
typedef int key_t;
typedef unsigned int useconds_t;
// glibc <sys/types.h> conveniences.
typedef unsigned int uint;
typedef unsigned short ushort;

// POSIX <sys/stat.h> permission bits and type tests (the CRT only has _S_IREAD/_S_IWRITE/_S_IFMT...).
#include <sys/types.h>
#include <sys/stat.h>
#ifndef S_IRUSR
#define S_IRUSR _S_IREAD
#define S_IWUSR _S_IWRITE
#define S_IXUSR _S_IEXEC
#define S_IRWXU (S_IRUSR | S_IWUSR | S_IXUSR)
#define S_IRGRP 0
#define S_IWGRP 0
#define S_IXGRP 0
#define S_IRWXG 0
#define S_IROTH 0
#define S_IWOTH 0
#define S_IXOTH 0
#define S_IRWXO 0
#endif
#ifndef S_ISDIR
#define S_ISDIR(m) (((m) & _S_IFMT) == _S_IFDIR)
#define S_ISREG(m) (((m) & _S_IFMT) == _S_IFREG)
#define S_ISLNK(m) 0
#endif

#ifndef PATH_MAX
#define PATH_MAX 4096
#endif

#ifdef __cplusplus
#include <errno.h>
#include <io.h>
#include <stdlib.h>
// POSIX realpath: absolute path of an EXISTING file (malloc'd when resolved is NULL, like glibc).
inline char* realpath(const char* path, char* resolved)
{
    if (!path) { errno = EINVAL; return nullptr; }
    if (_access(path, 0) != 0) { errno = ENOENT; return nullptr; }
    return _fullpath(resolved, path, PATH_MAX);
}
// GNU strerror_r (returns the message pointer); the XSI int-returning variant is not used here.
inline char* strerror_r(int errnum, char* buf, size_t buflen)
{
    strerror_s(buf, buflen, errnum);
    return buf;
}
#endif

#ifndef bzero
#define bzero(p, n) memset((p), 0, (n))
#endif

// POSIX strtok_r == CRT strtok_s (same argument order).
#ifndef strtok_r
#define strtok_r strtok_s
#endif

#ifndef strcasecmp
#define strcasecmp _stricmp
#endif
#ifndef strncasecmp
#define strncasecmp _strnicmp
#endif

#ifdef __cplusplus
// libstdc++ pulls these in transitively (e.g. <algorithm> via <string>); MSVC's STL does not, and
// MoonRay relies on it. Making them always available keeps upstream sources unchanged.
#include <algorithm>
#include <array>
#include <functional>
#include <iterator>
#include <limits>
#include <numeric>
#include <stdexcept>
#include <chrono>
#include <cmath>
#include <ctime>
#include <thread>
// glibc malloc_trim: returns freed heap to the OS; the Windows heap does this on its own.
inline int malloc_trim(size_t) { return 0; }
// POSIX sleeps (also used by files that only got <unistd.h> transitively on Linux).
inline int usleep(useconds_t usec) { std::this_thread::sleep_for(std::chrono::microseconds(usec)); return 0; }
inline unsigned int sleep(unsigned int seconds)
{
    std::this_thread::sleep_for(std::chrono::seconds(seconds));
    return 0;
}
inline int nanosleep(const struct timespec* req, struct timespec* rem)
{
    std::this_thread::sleep_for(std::chrono::seconds(req->tv_sec) + std::chrono::nanoseconds(req->tv_nsec));
    if (rem) { rem->tv_sec = 0; rem->tv_nsec = 0; }
    return 0;
}

// POSIX setenv/unsetenv on the CRT environment (_putenv_s with an empty value removes a variable).
inline int setenv(const char* name, const char* value, int overwrite)
{
    if (!overwrite && getenv(name)) return 0;
    return _putenv_s(name, value) == 0 ? 0 : -1;
}
inline int unsetenv(const char* name) { return _putenv_s(name, "") == 0 ? 0 : -1; }

// BSD finite(), which glibc still provides.
inline int finite(double x) { return std::isfinite(x) ? 1 : 0; }

// GNU sincos/sincosf (glibc extension) in the global namespace.
inline void sincos(double a, double* s, double* c) { *s = std::sin(a); *c = std::cos(a); }
inline void sincosf(float a, float* s, float* c) { *s = std::sin(a); *c = std::cos(a); }

// POSIX clock_gettime on std::chrono: the system clock for REALTIME, the steady clock for every other
// id. That includes the CPU-time clocks: Windows thread CPU times advance once per scheduler tick
// (~15 ms), too coarse for MoonRay's per-pixel timings, and its render threads stay busy anyway.
#ifndef CLOCK_REALTIME
#define CLOCK_REALTIME 0
#endif
#ifndef CLOCK_MONOTONIC
#define CLOCK_MONOTONIC 1
#endif
#define CLOCK_PROCESS_CPUTIME_ID 2
#define CLOCK_THREAD_CPUTIME_ID 3
#define CLOCK_MONOTONIC_RAW 4
typedef int clockid_t;
// POSIX re-entrant time conversions -> the CRT's _s variants (note the swapped argument order).
inline struct tm* localtime_r(const time_t* t, struct tm* out) { return localtime_s(out, t) == 0 ? out : nullptr; }
inline struct tm* gmtime_r(const time_t* t, struct tm* out) { return gmtime_s(out, t) == 0 ? out : nullptr; }
inline int clock_gettime(clockid_t id, struct timespec* ts)
{
    namespace chrono = std::chrono;
    constexpr long long nanosecondsPerSecond = 1000000000LL;
    const auto sinceEpoch = (id == CLOCK_REALTIME)
                          ? chrono::system_clock::now().time_since_epoch()
                          : chrono::duration_cast<chrono::system_clock::duration>(
                                chrono::steady_clock::now().time_since_epoch());
    const auto ns = chrono::duration_cast<chrono::nanoseconds>(sinceEpoch).count();
    ts->tv_sec = static_cast<time_t>(ns / nanosecondsPerSecond);
    ts->tv_nsec = static_cast<long>(ns % nanosecondsPerSecond);
    return 0;
}
#endif

#endif // _WIN32
