# Copyright 2026 theo-s | Gramoria
# SPDX-License-Identifier: Apache-2.0
# Imath's exported targets add /EHsc to every language; ISPC rejects it. Limit it to C++. Expects FILE.

file(READ "${FILE}" text)
string(REPLACE "INTERFACE_COMPILE_OPTIONS \"/EHsc\""
    "INTERFACE_COMPILE_OPTIONS \"$<$<COMPILE_LANGUAGE:CXX>:/EHsc>\"" text "${text}")
file(WRITE "${FILE}" "${text}")
