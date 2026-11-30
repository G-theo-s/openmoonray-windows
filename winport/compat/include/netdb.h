// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// getaddrinfo / gethostbyname / getservbyname come from Winsock (ws2tcpip.h). The services-database
// session calls (setservent/endservent) have no Winsock equivalent and nothing to release.
#pragma once
#include "sys/socket.h"

inline void setservent(int) {}
inline void endservent(void) {}
