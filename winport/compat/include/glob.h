// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// POSIX glob() for Windows, enough for MoonRay's UDIM texture lookup: wildcards ('*', '?') in the
// FILE NAME part of the pattern (directories are literal), '~' expanded with GLOB_TILDE. Results are
// "<dir>/<name>" sorted, like glob() without GLOB_NOSORT. Patterns and results are UTF-8, whatever the code
// page of the host program.
#pragma once
#include "winport_win32.h"
#include <stdlib.h>
#include <string.h>
#include <wctype.h>

#include <string>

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

inline std::wstring winport_glob_wide(const char* text)
{
    // text that is not UTF-8 is taken to be in the host's code page
    UINT page = CP_UTF8;
    int n = ::MultiByteToWideChar(page, MB_ERR_INVALID_CHARS, text, -1, nullptr, 0);
    if (n <= 0) {
        page = CP_ACP;
        n = ::MultiByteToWideChar(page, 0, text, -1, nullptr, 0);
    }
    if (n <= 1) return {};
    std::wstring wide(static_cast<size_t>(n), L'\0');
    ::MultiByteToWideChar(page, 0, text, -1, &wide[0], n);
    wide.resize(static_cast<size_t>(n) - 1);
    return wide;
}

// a malloc'ed copy, as glob_t holds
inline char* winport_glob_utf8(const std::wstring& wide)
{
    const int n = ::WideCharToMultiByte(CP_UTF8, 0, wide.c_str(), -1, nullptr, 0, nullptr, nullptr);
    char* text = n > 0 ? static_cast<char*>(malloc(static_cast<size_t>(n))) : nullptr;
    if (text) ::WideCharToMultiByte(CP_UTF8, 0, wide.c_str(), -1, text, n, nullptr, nullptr);
    return text;
}

// '*' and '?' against the long file name, case-insensitive like the file system. FindFirstFile also
// matches 8.3 short names ("*.tx" can find "a.txt" through "A~1.TXT"), which glob() must not.
inline bool winport_glob_match(const wchar_t* pat, const wchar_t* name)
{
    const wchar_t* star = nullptr;
    const wchar_t* resume = nullptr;
    while (*name) {
        if (*pat == L'*') { star = pat++; resume = name; continue; }
        if (*pat == L'?' || (*pat && towlower(*pat) == towlower(*name))) {
            ++pat;
            ++name;
            continue;
        }
        if (!star) return false;
        pat = star + 1;
        name = ++resume;
    }
    while (*pat == L'*') ++pat;
    return *pat == L'\0';
}

inline int glob(const char* pattern, int flags, int (*)(const char*, int), glob_t* g)
{
    if (!pattern || !g) return GLOB_ABORTED;
    std::wstring pat = winport_glob_wide(pattern);
    if ((flags & GLOB_TILDE) && pattern[0] == '~') {
        const wchar_t* home = _wgetenv(L"USERPROFILE");
        pat.replace(0, 1, home ? home : L"");
    }
    const size_t slash = pat.find_last_of(L"/\\");
    const std::wstring dir = slash == std::wstring::npos ? std::wstring() : pat.substr(0, slash + 1);

    g->gl_pathc = 0;
    g->gl_pathv = nullptr;
    size_t cap = 0;
    WIN32_FIND_DATAW fd;
    HANDLE h = ::FindFirstFileW(pat.c_str(), &fd);
    if (h != INVALID_HANDLE_VALUE) {
        do {
            if (wcscmp(fd.cFileName, L".") == 0 || wcscmp(fd.cFileName, L"..") == 0) continue;
            if (!winport_glob_match(pat.c_str() + dir.size(), fd.cFileName)) continue;
            if (g->gl_pathc + 1 >= cap) {
                cap = cap ? cap * 2 : 16;
                char** nv = static_cast<char**>(realloc(g->gl_pathv, cap * sizeof(char*)));
                if (!nv) { ::FindClose(h); globfree(g); return GLOB_NOSPACE; }
                g->gl_pathv = nv;
            }
            const bool mark = (flags & GLOB_MARK) && (fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY);
            char* path = winport_glob_utf8(dir + fd.cFileName + (mark ? L"/" : L""));
            if (!path) { ::FindClose(h); globfree(g); return GLOB_NOSPACE; }
            g->gl_pathv[g->gl_pathc++] = path;
        } while (::FindNextFileW(h, &fd));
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
