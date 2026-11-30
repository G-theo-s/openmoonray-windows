// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// <endian.h> (glibc) for Windows x64, which is always little-endian. The conversions stay macros, as glibc
// defines them, so code testing them with #ifdef keeps working.
#pragma once
#include <stdint.h>
#include <stdlib.h>

#define __LITTLE_ENDIAN 1234
#define __BIG_ENDIAN 4321
#define __BYTE_ORDER __LITTLE_ENDIAN
#define LITTLE_ENDIAN __LITTLE_ENDIAN
#define BIG_ENDIAN __BIG_ENDIAN
#define BYTE_ORDER __BYTE_ORDER

#define htobe16(x) _byteswap_ushort(static_cast<uint16_t>(x))
#define htobe32(x) _byteswap_ulong(static_cast<uint32_t>(x))
#define htobe64(x) _byteswap_uint64(static_cast<uint64_t>(x))
#define be16toh(x) _byteswap_ushort(static_cast<uint16_t>(x))
#define be32toh(x) _byteswap_ulong(static_cast<uint32_t>(x))
#define be64toh(x) _byteswap_uint64(static_cast<uint64_t>(x))
#define htole16(x) static_cast<uint16_t>(x)
#define htole32(x) static_cast<uint32_t>(x)
#define htole64(x) static_cast<uint64_t>(x)
#define le16toh(x) static_cast<uint16_t>(x)
#define le32toh(x) static_cast<uint32_t>(x)
#define le64toh(x) static_cast<uint64_t>(x)
