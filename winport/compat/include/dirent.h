// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// <dirent.h> (opendir/readdir/closedir/rewinddir) on FindFirstFile/FindNextFile.
#pragma once
#include "winport_win32.h"
#include <errno.h>
#include <stdlib.h>
#include <string.h>

#define DT_UNKNOWN 0
#define DT_DIR 4
#define DT_REG 8
#define DT_LNK 10

struct dirent {
    unsigned long d_ino;
    unsigned char d_type;
    char d_name[MAX_PATH];
};

typedef struct {
    HANDLE handle;
    WIN32_FIND_DATAA data;
    struct dirent entry;
    int first;
    char pattern[MAX_PATH + 3];
} DIR;

inline DIR* opendir(const char* name)
{
    if (!name || !*name) { errno = ENOENT; return nullptr; }
    DIR* d = static_cast<DIR*>(calloc(1, sizeof(DIR)));
    if (!d) { errno = ENOMEM; return nullptr; }
    size_t n = strlen(name);
    if (n > MAX_PATH - 1) { free(d); errno = ENAMETOOLONG; return nullptr; }
    memcpy(d->pattern, name, n);
    if (name[n - 1] != '/' && name[n - 1] != '\\') d->pattern[n++] = '\\';
    d->pattern[n++] = '*';
    d->pattern[n] = '\0';
    d->handle = ::FindFirstFileA(d->pattern, &d->data);
    if (d->handle == INVALID_HANDLE_VALUE) { free(d); errno = ENOENT; return nullptr; }
    d->first = 1;
    return d;
}

inline struct dirent* readdir(DIR* d)
{
    if (!d) return nullptr;
    if (!d->first && !::FindNextFileA(d->handle, &d->data)) return nullptr;
    d->first = 0;
    strncpy(d->entry.d_name, d->data.cFileName, MAX_PATH - 1);
    d->entry.d_name[MAX_PATH - 1] = '\0';
    d->entry.d_ino = 0;
    if (d->data.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT) d->entry.d_type = DT_LNK;
    else if (d->data.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) d->entry.d_type = DT_DIR;
    else d->entry.d_type = DT_REG;
    return &d->entry;
}

inline void rewinddir(DIR* d)
{
    if (!d) return;
    ::FindClose(d->handle);
    d->handle = ::FindFirstFileA(d->pattern, &d->data);
    d->first = 1;
}

inline int closedir(DIR* d)
{
    if (!d) return -1;
    ::FindClose(d->handle);
    free(d);
    return 0;
}
