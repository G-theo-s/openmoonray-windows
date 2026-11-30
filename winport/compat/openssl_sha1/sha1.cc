// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// FIPS 180-4 SHA-1 behind the OpenSSL names declared in openssl/sha.h and openssl/evp.h.
#include "openssl/evp.h"
#include "openssl/sha.h"

#include <cstdint>
#include <cstring>
#include <new>

struct evp_md_st { int id; };
struct evp_md_ctx_st {
    uint32_t h[5];
    uint64_t length;
    unsigned char block[64];
    size_t used;
};

namespace {

const evp_md_st kSha1 { 1 };

inline uint32_t rol(uint32_t v, int s) { return (v << s) | (v >> (32 - s)); }

void reset(evp_md_ctx_st& c)
{
    c.h[0] = 0x67452301u; c.h[1] = 0xEFCDAB89u; c.h[2] = 0x98BADCFEu; c.h[3] = 0x10325476u; c.h[4] = 0xC3D2E1F0u;
    c.length = 0;
    c.used = 0;
}

void compress(evp_md_ctx_st& c, const unsigned char* p)
{
    uint32_t w[80];
    for (int i = 0; i < 16; ++i) {
        // big-endian words
        w[i] = (uint32_t(p[4 * i]) << 24) | (uint32_t(p[4 * i + 1]) << 16) |
               (uint32_t(p[4 * i + 2]) << 8) | uint32_t(p[4 * i + 3]);
    }
    for (int i = 16; i < 80; ++i) {
        w[i] = rol(w[i - 3] ^ w[i - 8] ^ w[i - 14] ^ w[i - 16], 1);
    }
    uint32_t a = c.h[0], b = c.h[1], d3 = c.h[2], d = c.h[3], e = c.h[4];
    for (int i = 0; i < 80; ++i) {
        uint32_t f, k;
        if (i < 20)      { f = (b & d3) | (~b & d);           k = 0x5A827999u; }
        else if (i < 40) { f = b ^ d3 ^ d;                     k = 0x6ED9EBA1u; }
        else if (i < 60) { f = (b & d3) | (b & d) | (d3 & d);  k = 0x8F1BBCDCu; }
        else             { f = b ^ d3 ^ d;                     k = 0xCA62C1D6u; }
        const uint32_t t = rol(a, 5) + f + e + k + w[i];
        e = d; d = d3; d3 = rol(b, 30); b = a; a = t;
    }
    c.h[0] += a; c.h[1] += b; c.h[2] += d3; c.h[3] += d; c.h[4] += e;
}

void update(evp_md_ctx_st& c, const unsigned char* data, size_t n)
{
    c.length += uint64_t(n) * 8u;
    while (n > 0) {
        const size_t take = (64 - c.used < n) ? 64 - c.used : n;
        std::memcpy(c.block + c.used, data, take);
        c.used += take;
        data += take;
        n -= take;
        if (c.used == 64) {
            compress(c, c.block);
            c.used = 0;
        }
    }
}

void finish(evp_md_ctx_st& c, unsigned char* md)
{
    const uint64_t bits = c.length;
    const unsigned char pad = 0x80;
    update(c, &pad, 1);
    const unsigned char zero = 0;
    while (c.used != 56) {
        update(c, &zero, 1);
    }
    unsigned char len[8];
    for (int i = 0; i < 8; ++i) {
        len[i] = (unsigned char)(bits >> (56 - 8 * i));
    }
    std::memcpy(c.block + 56, len, 8);
    compress(c, c.block);
    for (int i = 0; i < 5; ++i) {
        md[4 * i] = (unsigned char)(c.h[i] >> 24);
        md[4 * i + 1] = (unsigned char)(c.h[i] >> 16);
        md[4 * i + 2] = (unsigned char)(c.h[i] >> 8);
        md[4 * i + 3] = (unsigned char)(c.h[i]);
    }
}

} // namespace

extern "C" {

unsigned char* SHA1(const unsigned char* data, size_t count, unsigned char* md)
{
    static thread_local unsigned char fallback[SHA_DIGEST_LENGTH];
    evp_md_ctx_st c;
    reset(c);
    update(c, data, count);
    unsigned char* out = md ? md : fallback;
    finish(c, out);
    return out;
}

const EVP_MD* EVP_sha1(void) { return &kSha1; }

EVP_MD_CTX* EVP_MD_CTX_new(void)
{
    evp_md_ctx_st* c = new (std::nothrow) evp_md_ctx_st;
    if (c) {
        reset(*c);
    }
    return c;
}

void EVP_MD_CTX_free(EVP_MD_CTX* ctx) { delete ctx; }

int EVP_DigestInit_ex(EVP_MD_CTX* ctx, const EVP_MD* type, ENGINE*)
{
    if (!ctx || type != &kSha1) {
        return 0;
    }
    reset(*ctx);
    return 1;
}

int EVP_DigestUpdate(EVP_MD_CTX* ctx, const void* data, size_t count)
{
    if (!ctx || (!data && count)) {
        return 0;
    }
    update(*ctx, static_cast<const unsigned char*>(data), count);
    return 1;
}

int EVP_DigestFinal_ex(EVP_MD_CTX* ctx, unsigned char* md, unsigned int* size)
{
    if (!ctx || !md) {
        return 0;
    }
    finish(*ctx, md);
    if (size) {
        *size = SHA_DIGEST_LENGTH;
    }
    return 1;
}

} // extern "C"
