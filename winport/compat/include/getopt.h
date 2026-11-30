// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// Minimal POSIX getopt (short options, "a:b" syntax, leading ':' for silent errors) for Windows.
// State lives in C++17 inline variables (one copy per DLL/exe, as each tool parses its own argv).
#pragma once
#include <stdio.h>
#include <string.h>

inline char* optarg = nullptr;
inline int optind = 1;
inline int opterr = 1;
inline int optopt = 0;
inline int winport_optpos = 1;

inline int getopt(int argc, char* const argv[], const char* optstring)
{
    optarg = nullptr;
    if (optind >= argc || !argv[optind] || argv[optind][0] != '-' || argv[optind][1] == '\0') return -1;
    if (strcmp(argv[optind], "--") == 0) { ++optind; return -1; }
    const int c = (unsigned char)argv[optind][winport_optpos];
    const char* spec = strchr(optstring, c);
    const bool silent = optstring[0] == ':';
    if (!spec || c == ':') {
        optopt = c;
        if (opterr && !silent) fprintf(stderr, "%s: unknown option -%c\n", argv[0], c);
        if (!argv[optind][++winport_optpos]) { ++optind; winport_optpos = 1; }
        return '?';
    }
    if (spec[1] == ':') {
        if (argv[optind][winport_optpos + 1]) {
            optarg = &argv[optind][winport_optpos + 1];
        } else if (optind + 1 < argc) {
            optarg = argv[++optind];
        } else {
            optopt = c;
            ++optind; winport_optpos = 1;
            if (opterr && !silent) fprintf(stderr, "%s: option -%c needs a value\n", argv[0], c);
            return silent ? ':' : '?';
        }
        ++optind; winport_optpos = 1;
        return c;
    }
    if (!argv[optind][++winport_optpos]) { ++optind; winport_optpos = 1; }
    return c;
}
