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
    // CaptureStackBackTrace takes at most 62 frames
    constexpr int maxFrames = 62;
    return static_cast<int>(::CaptureStackBackTrace(1, static_cast<DWORD>(size > maxFrames ? maxFrames : size),
                                                    buffer, nullptr));
}

// the result is one block the caller releases with free(), as glibc's
inline char** backtrace_symbols(void* const* buffer, int size)
{
    if (size <= 0) return nullptr;
    const size_t count = static_cast<size_t>(size);
    const size_t lineMax = MAX_PATH + 48;
    char** out = static_cast<char**>(malloc(sizeof(char*) * count + lineMax * count));
    if (!out) return nullptr;
    char* text = reinterpret_cast<char*>(out + size);
    for (size_t i = 0; i < count; ++i) {
        out[i] = text + lineMax * i;
        HMODULE mod = nullptr;
        char name[MAX_PATH] = "?";
        if (::GetModuleHandleExA(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
                                 static_cast<LPCSTR>(buffer[i]), &mod) && mod) {
            ::GetModuleFileNameA(mod, name, MAX_PATH);
        }
        const char* base = strrchr(name, '\\');
        base = base ? base + 1 : name;
        const auto offset = static_cast<unsigned long long>(static_cast<const char*>(buffer[i]) -
                                                            reinterpret_cast<const char*>(mod));
        snprintf(out[i], lineMax, "%s+0x%llx [%p]", base, offset, buffer[i]);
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
