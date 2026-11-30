// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// Extends the CRT <stdio.h> (via #include_next) with POSIX popen/pclose and getline.
#pragma once
#include_next <stdio.h>
#include <stdlib.h>

#ifndef popen
#define popen _popen
#define pclose _pclose
#endif

#ifdef __cplusplus
#include <stddef.h>
#include <stdint.h>
// POSIX getline: reads a line incl. '\n' into a malloc'd, growing buffer; -1 at EOF.
inline intptr_t getline(char** lineptr, size_t* n, FILE* stream)
{
    if (!lineptr || !n || !stream) return -1;
    if (!*lineptr || *n == 0) {
        *n = 256;
        *lineptr = static_cast<char*>(realloc(*lineptr, *n));
        if (!*lineptr) return -1;
    }
    size_t len = 0;
    int c;
    while ((c = fgetc(stream)) != EOF) {
        if (len + 2 > *n) {
            const size_t grow = *n * 2;
            char* p = static_cast<char*>(realloc(*lineptr, grow));
            if (!p) return -1;
            *lineptr = p;
            *n = grow;
        }
        (*lineptr)[len++] = static_cast<char>(c);
        if (c == '\n') break;
    }
    if (len == 0) return -1;
    (*lineptr)[len] = '\0';
    return static_cast<intptr_t>(len);
}
#endif
