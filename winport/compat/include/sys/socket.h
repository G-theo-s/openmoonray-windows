// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// BSD sockets for Windows = Winsock 2 (+ AF_UNIX via afunix.h), included by winport_win32.h before
// its macro clean-up. Winsock sockets cannot be used with read()/write()/close(): the code that does is
// changed in the sources to use recv()/send()/closesocket().
#pragma once
#include "../winport_win32.h"

#ifndef SHUT_RD
#define SHUT_RD SD_RECEIVE
#define SHUT_WR SD_SEND
#define SHUT_RDWR SD_BOTH
#endif
#ifndef MSG_NOSIGNAL
#define MSG_NOSIGNAL 0
#endif
typedef ADDRESS_FAMILY sa_family_t;

namespace winport_sock {
struct Startup {
    Startup() { WSADATA d; ::WSAStartup(MAKEWORD(2, 2), &d); }
};
inline void ensure() { static Startup s; }
} // namespace winport_sock
