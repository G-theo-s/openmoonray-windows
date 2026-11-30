// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// Extends the CRT <fcntl.h> (via #include_next) with POSIX fcntl() for the two uses MoonRay has on
// sockets: F_SETFL O_NONBLOCK (-> ioctlsocket FIONBIO) and F_SETFD FD_CLOEXEC (Windows sockets are
// not inherited by default, so it is a no-op).
#pragma once
#include_next <fcntl.h>
#include "winport_win32.h"
#include <errno.h>
#include <stdarg.h>

#ifndef F_GETFD
#define F_GETFD 1
#define F_SETFD 2
#define F_GETFL 3
#define F_SETFL 4
#define FD_CLOEXEC 1
#endif
#ifndef O_NONBLOCK
#define O_NONBLOCK 0x4000
#endif
#ifndef FNDELAY
#define FNDELAY O_NONBLOCK
#endif

inline int fcntl(int fd, int cmd, ...)
{
    va_list ap;
    va_start(ap, cmd);
    const long arg = (cmd == F_SETFL || cmd == F_SETFD) ? va_arg(ap, long) : 0;
    va_end(ap);
    switch (cmd) {
    case F_GETFD: case F_SETFD: case F_GETFL:
        return 0;
    case F_SETFL: {
        u_long nonblocking = (arg & O_NONBLOCK) ? 1 : 0;
        if (::ioctlsocket(static_cast<SOCKET>(fd), FIONBIO, &nonblocking) != 0) { errno = EBADF; return -1; }
        return 0;
    }
    default:
        errno = EINVAL;
        return -1;
    }
}
