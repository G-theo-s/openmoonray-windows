// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// <poll.h> on WSAPoll, which takes Winsock's struct pollfd and POLL* flags. Sockets only: MoonRay and
// Arras poll sockets, never pipes or files.
#pragma once
#include "winport_win32.h"

typedef unsigned long nfds_t;

inline int poll(struct pollfd* fds, nfds_t count, int timeoutMs)
{
    return ::WSAPoll(fds, count, timeoutMs);
}
