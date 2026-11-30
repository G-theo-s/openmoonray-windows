// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// <endian.h> (glibc) for Windows x64, which is always little-endian.
#pragma once
#include <stdint.h>
#include <stdlib.h>

#define __LITTLE_ENDIAN 1234
#define __BIG_ENDIAN 4321
#define __BYTE_ORDER __LITTLE_ENDIAN
#define LITTLE_ENDIAN __LITTLE_ENDIAN
#define BIG_ENDIAN __BIG_ENDIAN
#define BYTE_ORDER __BYTE_ORDER

#define htobe16(x) _byteswap_ushort((uint16_t)(x))
#define htobe32(x) _byteswap_ulong((uint32_t)(x))
#define htobe64(x) _byteswap_uint64((uint64_t)(x))
#define be16toh(x) _byteswap_ushort((uint16_t)(x))
#define be32toh(x) _byteswap_ulong((uint32_t)(x))
#define be64toh(x) _byteswap_uint64((uint64_t)(x))
#define htole16(x) ((uint16_t)(x))
#define htole32(x) ((uint32_t)(x))
#define htole64(x) ((uint64_t)(x))
#define le16toh(x) ((uint16_t)(x))
#define le32toh(x) ((uint32_t)(x))
#define le64toh(x) ((uint64_t)(x))
