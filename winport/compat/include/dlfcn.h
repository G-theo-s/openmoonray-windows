// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// <dlfcn.h> on LoadLibrary/GetProcAddress, for MoonRay's shader DSOs (rdl2 Dso). DLLs load with
// LOAD_WITH_ALTERED_SEARCH_PATH so a DSO's own dependencies resolve from its directory first, as
// RPATH $ORIGIN does on Linux. dlerror() follows POSIX: the last error once, then NULL.
#pragma once
#include "winport_win32.h"
#include <stdio.h>
#include <string.h>

#define RTLD_LAZY 0x0001
#define RTLD_NOW 0x0002
#define RTLD_GLOBAL 0x0100
#define RTLD_LOCAL 0x0000
#define RTLD_NODELETE 0x1000
#define RTLD_NOLOAD 0x0004
#define RTLD_DEFAULT nullptr

namespace winport_dl {
inline char* errbuf() { static thread_local char buf[512] = {0}; return buf; }
inline void setError(const char* what, const char* arg)
{
    char sys[256] = {0};
    ::FormatMessageA(FORMAT_MESSAGE_FROM_SYSTEM | FORMAT_MESSAGE_IGNORE_INSERTS, nullptr, ::GetLastError(),
                     0, sys, static_cast<DWORD>(sizeof(sys)), nullptr);
    for (char* p = sys; *p; ++p) if (*p == '\r' || *p == '\n') *p = ' ';
    snprintf(errbuf(), 512, "%s(%s): %s", what, arg ? arg : "", sys);
}
} // namespace winport_dl

inline void* dlopen(const char* file, int flags)
{
    if (!file) return ::GetModuleHandleA(nullptr);
    char path[MAX_PATH * 2];
    strncpy(path, file, sizeof(path) - 1);
    path[sizeof(path) - 1] = '\0';
    for (char* p = path; *p; ++p) if (*p == '/') *p = '\\';
    HMODULE h = (flags & RTLD_NOLOAD) ? ::GetModuleHandleA(path)
                                      : ::LoadLibraryExA(path, nullptr, LOAD_WITH_ALTERED_SEARCH_PATH);
    if (!h && !(flags & RTLD_NOLOAD) && ::GetLastError() == ERROR_MOD_NOT_FOUND) {
        // dependencies not on PATH: also search the directories registered with AddDllDirectory
        // (Python's os.add_dll_directory), which LOAD_WITH_ALTERED_SEARCH_PATH ignores
        h = ::LoadLibraryExA(path, nullptr, LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR | LOAD_LIBRARY_SEARCH_DEFAULT_DIRS);
    }
    if (!h) winport_dl::setError("dlopen", file);
    return h;
}

inline void* dlsym(void* handle, const char* name)
{
    HMODULE h = handle ? static_cast<HMODULE>(handle) : ::GetModuleHandleA(nullptr);
    void* p = reinterpret_cast<void*>(::GetProcAddress(h, name));
    if (!p) winport_dl::setError("dlsym", name);
    return p;
}

inline int dlclose(void* handle)
{
    if (!handle) return 0;
    if (!::FreeLibrary(static_cast<HMODULE>(handle))) {
        winport_dl::setError("dlclose", "");
        return -1;
    }
    return 0;
}

inline char* dlerror(void)
{
    static thread_local char out[512];
    char* e = winport_dl::errbuf();
    if (!e[0]) return nullptr;
    memcpy(out, e, sizeof(out));
    e[0] = '\0';
    return out;
}

typedef struct {
    const char* dli_fname;
    void* dli_fbase;
    const char* dli_sname;
    void* dli_saddr;
} Dl_info;

inline int dladdr(const void* addr, Dl_info* info)
{
    static thread_local char name[MAX_PATH];
    HMODULE h = nullptr;
    if (!::GetModuleHandleExA(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
                              static_cast<LPCSTR>(addr), &h)) {
        return 0;
    }
    ::GetModuleFileNameA(h, name, MAX_PATH);
    info->dli_fname = name;
    info->dli_fbase = h;
    info->dli_sname = nullptr;
    info->dli_saddr = nullptr;
    return 1;
}
