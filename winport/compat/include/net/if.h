// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// <net/if.h> interface flags, as getifaddrs (ifaddrs.h) reports them. Winsock defines some of them for
// its own INTERFACE_INFO; those definitions are kept.
#pragma once
#include "../winport_win32.h"

#ifndef IFF_UP
#define IFF_UP 0x1
#endif
#ifndef IFF_BROADCAST
#define IFF_BROADCAST 0x2
#endif
#ifndef IFF_LOOPBACK
#define IFF_LOOPBACK 0x8
#endif
#ifndef IFF_MULTICAST
#define IFF_MULTICAST 0x1000
#endif
#ifndef IFF_RUNNING
#define IFF_RUNNING 0x40
#endif
#ifndef IF_NAMESIZE
#define IF_NAMESIZE 16
#endif
