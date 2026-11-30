// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// <sys/ioctl.h>: only TIOCGWINSZ (terminal size, used for MoonRay's stats tables) on the console API.
#pragma once
#include "../winport_win32.h"
#include <errno.h>
#include <stdarg.h>

#define TIOCGWINSZ 0x5413
struct winsize {
    unsigned short ws_row;
    unsigned short ws_col;
    unsigned short ws_xpixel;
    unsigned short ws_ypixel;
};

inline int ioctl(int fd, unsigned long request, ...)
{
    if (request != TIOCGWINSZ) { errno = EINVAL; return -1; }
    va_list ap;
    va_start(ap, request);
    struct winsize* w = va_arg(ap, struct winsize*);
    va_end(ap);
    HANDLE h = ::GetStdHandle(fd == 2 ? STD_ERROR_HANDLE : STD_OUTPUT_HANDLE);
    CONSOLE_SCREEN_BUFFER_INFO info;
    if (!w || !::GetConsoleScreenBufferInfo(h, &info)) { errno = ENOTTY; return -1; }
    w->ws_col = (unsigned short)(info.srWindow.Right - info.srWindow.Left + 1);
    w->ws_row = (unsigned short)(info.srWindow.Bottom - info.srWindow.Top + 1);
    w->ws_xpixel = 0;
    w->ws_ypixel = 0;
    return 0;
}
