# Usage: cmake -DSOURCE_DIR=<cppunit source> -P cppunit.cmake
# Adds the Windows CMake build (windows/cppunit/CMakeLists.txt). Safe to run more than once.
# B045: see building/MAINTAINERS.md#b045.

file(COPY_FILE "${CMAKE_CURRENT_LIST_DIR}/cppunit/CMakeLists.txt" "${SOURCE_DIR}/CMakeLists.txt")
