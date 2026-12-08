// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// <unistd.h> for Windows: the subset MoonRay uses, mapped to the CRT / Win32.
#pragma once
#include "winport_prelude.h"
#include <direct.h>
#include <fcntl.h>
#include <io.h>
#include <process.h>
#include <stdlib.h>
#include "winport_win32.h"

#ifndef F_OK
#define F_OK 0
#endif
#ifndef W_OK
#define W_OK 2
#endif
#ifndef R_OK
#define R_OK 4
#endif
#ifndef X_OK
#define X_OK 0
#endif

#ifndef STDIN_FILENO
#define STDIN_FILENO 0
#define STDOUT_FILENO 1
#define STDERR_FILENO 2
#endif

#define _SC_CLK_TCK 2
#define _SC_PAGESIZE 30
#define _SC_PAGE_SIZE _SC_PAGESIZE
#define _SC_NPROCESSORS_ONLN 84
#define _SC_NPROCESSORS_CONF 83
#define _SC_PHYS_PAGES 85

inline int access(const char* path, int mode) { return _access(path, mode & 6); }
inline int unlink(const char* path) { return _unlink(path); }
inline char* getcwd(char* buf, size_t size) { return _getcwd(buf, static_cast<int>(size)); }
// GNU get_current_dir_name: malloc'd copy of the cwd (caller frees), like _getcwd(NULL, 0).
inline char* get_current_dir_name(void) { return _getcwd(nullptr, 0); }
inline int chdir(const char* path) { return _chdir(path); }
inline int rmdir(const char* path) { return _rmdir(path); }
inline int isatty(int fd) { return _isatty(fd); }
inline int dup(int fd) { return _dup(fd); }
inline int dup2(int a, int b) { return _dup2(a, b); }
inline int close(int fd) { return _close(fd); }
inline int fsync(int fd) { return _commit(fd); }
inline int getpid(void) { return _getpid(); }
inline int getppid(void) { return 0; }
inline unsigned int getuid(void) { return 0; }
inline unsigned int geteuid(void) { return 0; }
inline unsigned int getgid(void) { return 0; }
// sleep()/usleep() live in winport_prelude.h (force-included): Linux code also gets them without unistd.h.
inline long sysconf(int name)
{
    SYSTEM_INFO si;
    ::GetSystemInfo(&si);
    switch (name) {
    case _SC_PAGESIZE: return static_cast<long>(si.dwPageSize);
    case _SC_CLK_TCK: return 100; // Linux USER_HZ; only scales /proc tick counts, which Windows lacks
    case _SC_NPROCESSORS_ONLN:
    case _SC_NPROCESSORS_CONF: return static_cast<long>(::GetActiveProcessorCount(ALL_PROCESSOR_GROUPS));
    case _SC_PHYS_PAGES: {
        MEMORYSTATUSEX ms{};
        ms.dwLength = sizeof(ms);
        if (!::GlobalMemoryStatusEx(&ms)) return -1;
        return static_cast<long>(ms.ullTotalPhys / si.dwPageSize); // 4 KiB pages: 8 TiB fits a 32-bit long
    }
    default: return -1;
    }
}
inline int gethostname(char* name, size_t len)
{
    DWORD n = static_cast<DWORD>(len);
    return ::GetComputerNameExA(ComputerNameDnsHostname, name, &n) ? 0 : -1;
}
// readlink: no symlink reading on Windows, except Linux's "/proc/self/exe" idiom (the running
// executable's path), which MoonRay uses to locate its install - answered with GetModuleFileName.
inline ssize_t readlink(const char* path, char* buf, size_t size)
{
    if (path && strcmp(path, "/proc/self/exe") == 0 && buf && size) {
        const DWORD n = ::GetModuleFileNameA(nullptr, buf, static_cast<DWORD>(size));
        if (n == 0 || n >= size) { errno = ENAMETOOLONG; return -1; }
        for (DWORD i = 0; i < n; ++i) if (buf[i] == '\\') buf[i] = '/';
        return static_cast<ssize_t>(n); // like readlink: NOT null-terminated by contract (callers terminate)
    }
    errno = EINVAL;
    return -1;
}
// POSIX mkdir(path, mode) (<sys/stat.h> on Linux); the mode is ignored on Windows.
inline int mkdir(const char* path, int) { return _mkdir(path); }
// POSIX creat(path, 0666): the CRT rejects (EINVAL / invalid-parameter handler) any mode bit other
// than _S_IREAD|_S_IWRITE, and must not translate newlines.
inline int winport_creat(const char* path, int mode)
{
    const int pmode = ((mode & 0444) ? _S_IREAD : 0) | ((mode & 0222) ? _S_IWRITE : 0);
    return _open(path, _O_CREAT | _O_TRUNC | _O_WRONLY | _O_BINARY, pmode ? pmode : _S_IREAD | _S_IWRITE);
}
#define creat winport_creat
