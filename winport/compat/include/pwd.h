// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// <pwd.h>: getpwuid/getpwnam answer for the current Windows user (name, home = %USERPROFILE%).
#pragma once
#include "winport_prelude.h"
#include "winport_win32.h"
#include <stdlib.h>
#include <string.h>

struct passwd {
    char* pw_name;
    char* pw_passwd;
    uid_t pw_uid;
    gid_t pw_gid;
    char* pw_gecos;
    char* pw_dir;
    char* pw_shell;
};

inline struct passwd* getpwuid(uid_t)
{
    static thread_local char name[256];
    static thread_local char dir[MAX_PATH];
    static thread_local char empty[1] = {0};
    static thread_local struct passwd pw;
    DWORD n = static_cast<DWORD>(sizeof(name));
    if (!::GetUserNameA(name, &n)) strcpy(name, "user");
    const char* home = getenv("USERPROFILE");
    strncpy(dir, home ? home : "C:\\", sizeof(dir) - 1);
    dir[sizeof(dir) - 1] = '\0';
    pw.pw_name = name; pw.pw_passwd = empty; pw.pw_uid = 0; pw.pw_gid = 0;
    pw.pw_gecos = name; pw.pw_dir = dir; pw.pw_shell = empty;
    return &pw;
}
inline struct passwd* getpwnam(const char*) { return getpwuid(0); }
