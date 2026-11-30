// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// glibc <execinfo.h> backtrace/backtrace_symbols on CaptureStackBackTrace. Symbols are
// "module.dll+0xOFFSET [0xADDRESS]" (no dbghelp dependency); one malloc'd block, as with glibc.
#pragma once
#include "winport_win32.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

inline int backtrace(void** buffer, int size)
{
    if (size <= 0) return 0;
    return (int)::CaptureStackBackTrace(1, (DWORD)(size > 62 ? 62 : size), buffer, nullptr);
}

inline char** backtrace_symbols(void* const* buffer, int size)
{
    if (size <= 0) return nullptr;
    const size_t lineMax = MAX_PATH + 48;
    char** out = (char**)malloc(sizeof(char*) * (size_t)size + lineMax * (size_t)size);
    if (!out) return nullptr;
    char* text = (char*)(out + size);
    for (int i = 0; i < size; ++i) {
        out[i] = text + lineMax * (size_t)i;
        HMODULE mod = nullptr;
        char name[MAX_PATH] = "?";
        if (::GetModuleHandleExA(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
                                 (LPCSTR)buffer[i], &mod) && mod) {
            ::GetModuleFileNameA(mod, name, MAX_PATH);
        }
        const char* base = strrchr(name, '\\');
        base = base ? base + 1 : name;
        snprintf(out[i], lineMax, "%s+0x%llx [%p]", base,
                 (unsigned long long)((const char*)buffer[i] - (const char*)mod), buffer[i]);
    }
    return out;
}

inline void backtrace_symbols_fd(void* const* buffer, int size, int)
{
    char** s = backtrace_symbols(buffer, size);
    if (!s) return;
    for (int i = 0; i < size; ++i) fprintf(stderr, "%s\n", s[i]);
    free(s);
}
