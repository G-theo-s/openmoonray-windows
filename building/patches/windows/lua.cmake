# Usage: cmake -DSOURCE_DIR=<lua source> -P lua.cmake
# Adds the Windows CMake build (windows/lua/CMakeLists.txt). Safe to run more than once.
# B045: see building/MAINTAINERS.md#b045.

file(COPY_FILE "${CMAKE_CURRENT_LIST_DIR}/lua/CMakeLists.txt" "${SOURCE_DIR}/CMakeLists.txt")
