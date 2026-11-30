// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// <cxxabi.h> for the MSVC ABI. typeid(T).name() is already human-readable there ("class Foo"), so
// demangling returns a malloc'd copy with the "class "/"struct " prefixes removed (caller frees).
#pragma once
#include <stdlib.h>
#include <string.h>

namespace abi {

inline char* __cxa_demangle(const char* mangled, char* outputBuffer, size_t* length, int* status)
{
    if (!mangled) {
        if (status) *status = -3;
        return nullptr;
    }
    const char* s = mangled;
    if (strncmp(s, "class ", 6) == 0) s += 6;
    else if (strncmp(s, "struct ", 7) == 0) s += 7;
    const size_t n = strlen(s) + 1;
    // the caller frees the result with free(), so it must come from the C heap
    char* out = (outputBuffer && length && *length >= n) ? outputBuffer
                                                          : static_cast<char*>(realloc(outputBuffer, n));
    if (!out) {
        if (status) *status = -1;
        return nullptr;
    }
    memcpy(out, s, n);
    if (length) *length = n;
    if (status) *status = 0;
    return out;
}

} // namespace abi
