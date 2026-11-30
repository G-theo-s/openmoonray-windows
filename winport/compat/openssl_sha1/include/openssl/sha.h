// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// Windows stand-in for the tiny slice of OpenSSL that scene_rdl2 uses (SHA-1 only), so the
// renderer does not need an OpenSSL build. Same names and signatures as OpenSSL.
#pragma once
#include <stddef.h>

#define SHA_DIGEST_LENGTH 20

#ifdef __cplusplus
extern "C" {
#endif

unsigned char* SHA1(const unsigned char* data, size_t count, unsigned char* md);

#ifdef __cplusplus
}
#endif
