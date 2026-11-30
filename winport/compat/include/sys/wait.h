// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
//
// <sys/wait.h> for Windows: the status macros, with the Linux encoding (exit code in bits 8-15,
// terminating signal in bits 0-6). There is no waitpid(): Arras collects exits through
// arras4_core's WindowsProcess, which reports statuses in this encoding.
#pragma once

#define WNOHANG 1
#define WUNTRACED 2

#define WEXITSTATUS(s) (((s) >> 8) & 0xff)
#define WTERMSIG(s) ((s) & 0x7f)
#define WIFEXITED(s) (WTERMSIG(s) == 0)
#define WIFSIGNALED(s) (WTERMSIG(s) != 0 && WTERMSIG(s) != 0x7f)
#define WIFSTOPPED(s) (((s) & 0xff) == 0x7f)
#define WSTOPSIG(s) WEXITSTATUS(s)
