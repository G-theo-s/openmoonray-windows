// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// Extends the CRT <fenv.h> (via #include_next) with the glibc floating-point trap controls
// feenableexcept / fedisableexcept / fegetexcept, on _controlfp_s. The CRT's FE_* flags have the
// values of its exception mask bits (_EM_*), where a set bit masks (disables) that trap.
#pragma once
#include_next <fenv.h>
#include <float.h>

#ifdef __cplusplus
inline int fegetexcept(void)
{
    unsigned int control = 0;
    _controlfp_s(&control, 0, 0);
    return static_cast<int>(~control & FE_ALL_EXCEPT);
}

// both return the traps that were enabled before the call, as glibc's
inline int feenableexcept(int excepts)
{
    const int previous = fegetexcept();
    unsigned int control = 0;
    _controlfp_s(&control, 0, static_cast<unsigned int>(excepts & FE_ALL_EXCEPT));
    return previous;
}

inline int fedisableexcept(int excepts)
{
    const int previous = fegetexcept();
    const unsigned int bits = static_cast<unsigned int>(excepts & FE_ALL_EXCEPT);
    unsigned int control = 0;
    _controlfp_s(&control, bits, bits);
    return previous;
}
#endif
