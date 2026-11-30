// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// <grp.h>: Windows has no POSIX groups; getgrgid reports a single "users" group.
#pragma once
#include "winport_prelude.h"

struct group {
    char* gr_name;
    char* gr_passwd;
    gid_t gr_gid;
    char** gr_mem;
};

inline struct group* getgrgid(gid_t gid)
{
    static char name[] = "users";
    static char empty[] = "";
    static char* members[] = { nullptr };
    static struct group g;
    g.gr_name = name; g.gr_passwd = empty; g.gr_gid = gid; g.gr_mem = members;
    return &g;
}
