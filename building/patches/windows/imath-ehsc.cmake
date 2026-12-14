# Usage: cmake -DFILE=<ImathTargets.cmake> -P imath-ehsc.cmake
# Imath's exported targets add /EHsc to every language; ISPC rejects it. Limits it to C++.
# Safe to run more than once.
# B045: see building/MAINTAINERS.md#b045.

file(READ "${FILE}" text)
string(REPLACE "INTERFACE_COMPILE_OPTIONS \"/EHsc\""
               "INTERFACE_COMPILE_OPTIONS \"$<$<COMPILE_LANGUAGE:CXX>:/EHsc>\"" text "${text}"
)
file(WRITE "${FILE}" "${text}")
