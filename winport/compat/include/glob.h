// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// POSIX glob() for Windows, enough for MoonRay's UDIM texture lookup: wildcards ('*', '?') in the
// FILE NAME part of the pattern (directories are literal), '~' expanded with GLOB_TILDE. Results are
// "<dir>/<name>" sorted, like glob() without GLOB_NOSORT.
#pragma once
#include "winport_win32.h"
#include <ctype.h>
#include <stdlib.h>
#include <string.h>

#define GLOB_ERR 0x0001
#define GLOB_MARK 0x0002
#define GLOB_NOSORT 0x0004
#define GLOB_NOCHECK 0x0010
#define GLOB_TILDE 0x0800
#define GLOB_NOSPACE 1
#define GLOB_ABORTED 2
#define GLOB_NOMATCH 3

typedef struct {
    size_t gl_pathc;
    char** gl_pathv;
    size_t gl_offs;
} glob_t;

inline void globfree(glob_t* g)
{
    if (!g || !g->gl_pathv) return;
    for (size_t i = 0; i < g->gl_pathc; ++i) free(g->gl_pathv[i]);
    free(g->gl_pathv);
    g->gl_pathv = nullptr;
    g->gl_pathc = 0;
}

inline int winport_glob_cmp(const void* a, const void* b)
{
    return strcmp(*static_cast<char* const*>(a), *static_cast<char* const*>(b));
}

inline int winport_glob_lower(char c)
{
    return tolower(static_cast<unsigned char>(c));
}

// '*' and '?' against the long file name, case-insensitive like the file system. FindFirstFile also
// matches 8.3 short names ("*.tx" can find "a.txt" through "A~1.TXT"), which glob() must not.
inline bool winport_glob_match(const char* pat, const char* name)
{
    const char* star = nullptr;
    const char* resume = nullptr;
    while (*name) {
        if (*pat == '*') { star = pat++; resume = name; continue; }
        if (*pat == '?' || (*pat && winport_glob_lower(*pat) == winport_glob_lower(*name))) {
            ++pat;
            ++name;
            continue;
        }
        if (!star) return false;
        pat = star + 1;
        name = ++resume;
    }
    while (*pat == '*') ++pat;
    return *pat == '\0';
}

inline int glob(const char* pattern, int flags, int (*)(const char*, int), glob_t* g)
{
    if (!pattern || !g) return GLOB_ABORTED;
    char pat[MAX_PATH * 2];
    if ((flags & GLOB_TILDE) && pattern[0] == '~') {
        const char* home = getenv("USERPROFILE");
        snprintf(pat, sizeof(pat), "%s%s", home ? home : "", pattern + 1);
    } else {
        snprintf(pat, sizeof(pat), "%s", pattern);
    }
    const char* slash = nullptr;
    for (const char* p = pat; *p; ++p) if (*p == '/' || *p == '\\') slash = p;
    char dir[MAX_PATH * 2] = "";
    if (slash) {
        const size_t dirLength = static_cast<size_t>(slash - pat + 1);
        memcpy(dir, pat, dirLength);
        dir[dirLength] = '\0';
    }

    g->gl_pathc = 0;
    g->gl_pathv = nullptr;
    size_t cap = 0;
    WIN32_FIND_DATAA fd;
    HANDLE h = ::FindFirstFileA(pat, &fd);
    if (h != INVALID_HANDLE_VALUE) {
        do {
            if (strcmp(fd.cFileName, ".") == 0 || strcmp(fd.cFileName, "..") == 0) continue;
            if (!winport_glob_match(slash ? slash + 1 : pat, fd.cFileName)) continue;
            if (g->gl_pathc + 1 >= cap) {
                cap = cap ? cap * 2 : 16;
                char** nv = static_cast<char**>(realloc(g->gl_pathv, cap * sizeof(char*)));
                if (!nv) { ::FindClose(h); globfree(g); return GLOB_NOSPACE; }
                g->gl_pathv = nv;
            }
            const size_t n = strlen(dir) + strlen(fd.cFileName) + 2;
            char* s = static_cast<char*>(malloc(n));
            snprintf(s, n, "%s%s%s", dir, fd.cFileName,
                     ((flags & GLOB_MARK) && (fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY)) ? "/" : "");
            g->gl_pathv[g->gl_pathc++] = s;
        } while (::FindNextFileA(h, &fd));
        ::FindClose(h);
    }
    if (g->gl_pathc == 0) {
        if (flags & GLOB_NOCHECK) {
            g->gl_pathv = static_cast<char**>(calloc(2, sizeof(char*)));
            g->gl_pathv[0] = _strdup(pattern);
            g->gl_pathc = 1;
            return 0;
        }
        return GLOB_NOMATCH;
    }
    g->gl_pathv[g->gl_pathc] = nullptr;
    if (!(flags & GLOB_NOSORT)) qsort(g->gl_pathv, g->gl_pathc, sizeof(char*), winport_glob_cmp);
    return 0;
}
