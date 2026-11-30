// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// <libgen.h> basename/dirname for Windows (accepts '/' and '\'). Like glibc, they may modify the
// argument and return a pointer into it (or into static storage for empty/root input).
#pragma once
#include <string.h>

inline char* basename(char* path)
{
    static char dot[] = ".";
    if (!path || !*path) return dot;
    size_t n = strlen(path);
    while (n > 1 && (path[n - 1] == '/' || path[n - 1] == '\\')) path[--n] = '\0';
    char* last = path;
    for (char* p = path; *p; ++p) {
        if ((*p == '/' || *p == '\\') && p[1]) last = p + 1;
    }
    return last;
}

inline char* dirname(char* path)
{
    static char dot[] = ".";
    if (!path || !*path) return dot;
    size_t n = strlen(path);
    while (n > 1 && (path[n - 1] == '/' || path[n - 1] == '\\')) path[--n] = '\0';
    char* slash = nullptr;
    for (char* p = path; *p; ++p) {
        if (*p == '/' || *p == '\\') slash = p;
    }
    if (!slash) return dot;
    if (slash == path) { path[1] = '\0'; return path; }
    *slash = '\0';
    return path;
}
