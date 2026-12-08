// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// <sys/ipc.h> constants for the Windows System V shared-memory stand-in (sys/shm.h).
#pragma once
#include "../winport_prelude.h"

#define IPC_PRIVATE static_cast<key_t>(0)
#define IPC_CREAT  01000
#define IPC_EXCL   02000
#define IPC_NOWAIT 04000
#define IPC_RMID 0
#define IPC_SET  1
#define IPC_STAT 2

struct ipc_perm {
    key_t key;
    uid_t uid;
    gid_t gid;
    uid_t cuid;
    gid_t cgid;
    unsigned short mode;
};
