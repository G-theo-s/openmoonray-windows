// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// The ONE place compat headers pull in <windows.h>: lean, no GDI/min/max, and the macros that
// collide with ordinary C++ identifiers in MoonRay are removed afterwards.
#pragma once
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif
#ifndef NOGDI
#define NOGDI
#endif
// Upstream DebugLog.h includes <windows.h> itself and then #undefs near/far, which the SDK headers
// below still need (FAR -> far); restore them while the SDK is parsed.
#ifndef far
#define far
#endif
#ifndef near
#define near
#endif
#include <windows.h>
// Every SDK header the compat layer needs is included HERE, before the macro clean-up below
// (Winsock itself uses CONST/VOID/IN/OUT, so it must be parsed while they still exist).
#include <winsock2.h>
#include <ws2tcpip.h>
#include <afunix.h>
#pragma comment(lib, "ws2_32.lib")
// IP Helper (network interface counters for mcrt_dataio's SysUsage): uses VOID/CONST, so parsed here too
#include <iphlpapi.h>
#pragma comment(lib, "iphlpapi.lib")
#undef ERROR
#undef DELETE
#undef IN
#undef OUT
#undef OPTIONAL
#undef near
#undef far
#undef interface
#undef small
#undef TRANSPARENT
#undef OPAQUE
#undef DIFFERENCE
#undef RELATIVE
#undef ABSOLUTE
#undef CONST
#undef VOID
#undef BOOLEAN
#undef GetObject
#undef CreateFile
#undef GetMessage
#undef SendMessage
#undef PostMessage
#undef LoadImage
#undef DrawText
#undef GetCurrentTime
// FAR/NEAR expand to far/near, which MoonRay needs as plain identifiers (upstream DebugLog.h #undefs
// them). Make FAR/NEAR themselves empty so SDK macros like FD_SET still expand correctly.
#undef FAR
#define FAR
#undef NEAR
#define NEAR
