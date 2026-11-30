// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// Windows stand-in for the EVP digest calls scene_rdl2 uses, SHA-1 only. Same names and return
// conventions as OpenSSL (1 = success).
#pragma once
#include <stddef.h>
#include "sha.h"

#define EVP_MAX_MD_SIZE 64

#ifdef __cplusplus
extern "C" {
#endif

typedef struct evp_md_st EVP_MD;
typedef struct evp_md_ctx_st EVP_MD_CTX;
typedef struct engine_st ENGINE;

const EVP_MD* EVP_sha1(void);
EVP_MD_CTX* EVP_MD_CTX_new(void);
void EVP_MD_CTX_free(EVP_MD_CTX* ctx);
int EVP_DigestInit_ex(EVP_MD_CTX* ctx, const EVP_MD* type, ENGINE* impl);
int EVP_DigestUpdate(EVP_MD_CTX* ctx, const void* data, size_t count);
int EVP_DigestFinal_ex(EVP_MD_CTX* ctx, unsigned char* md, unsigned int* size);

#ifdef __cplusplus
}
#endif
