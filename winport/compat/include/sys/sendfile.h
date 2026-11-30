// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// Linux sendfile(out_fd, in_fd, *offset, count) for FILE descriptors (MoonRay's ImageWriteCache copies
// its temp file this way), as a buffered read/write loop on CRT descriptors. Same contract: reads
// from *offset (updated) without moving in_fd's position when offset is non-NULL; returns bytes sent.
#pragma once
#include "../winport_prelude.h"
#include <errno.h>
#include <io.h>
#include <stdlib.h>

#include <memory>
#include <new>

inline ssize_t sendfile(int out_fd, int in_fd, long long* offset, size_t count)
{
    const long long saved = offset ? _lseeki64(in_fd, 0, SEEK_CUR) : 0;
    if (offset && _lseeki64(in_fd, *offset, SEEK_SET) < 0) return -1;
    constexpr size_t chunk = 1 << 20;
    const std::unique_ptr<char[]> buf(new (std::nothrow) char[chunk]);
    if (!buf) { errno = ENOMEM; return -1; }
    size_t done = 0;
    while (done < count) {
        const unsigned want = static_cast<unsigned>((count - done) < chunk ? (count - done) : chunk);
        const int got = _read(in_fd, buf.get(), want);
        if (got < 0) return -1;
        if (got == 0) break;
        int put = 0;
        while (put < got) {
            const int w = _write(out_fd, buf.get() + put, static_cast<unsigned>(got - put));
            if (w < 0) return -1;
            put += w;
        }
        done += static_cast<size_t>(got);
    }
    if (offset) {
        *offset += static_cast<long long>(done);
        _lseeki64(in_fd, saved, SEEK_SET);
    }
    return static_cast<ssize_t>(done);
}

// Callers declaring the offset as off_t (32-bit `long` on Windows).
inline ssize_t sendfile(int out_fd, int in_fd, off_t* offset, size_t count)
{
    long long pos = offset ? static_cast<long long>(*offset) : 0;
    const ssize_t r = sendfile(out_fd, in_fd, offset ? &pos : static_cast<long long*>(nullptr), count);
    if (offset) *offset = static_cast<off_t>(pos);
    return r;
}
