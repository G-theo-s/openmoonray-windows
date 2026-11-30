# Copyright 2026 theo-s | Gramoria
# SPDX-License-Identifier: Apache-2.0
# cppunit ships autotools + old VS projects; this builds it as a static library (tests only) with
# the headers installed under include/cppunit, which FindCppUnit (CPPUNIT_ROOT) understands.
cmake_minimum_required(VERSION 3.23)
project(cppunit CXX)
set(CMAKE_CXX_STANDARD 17)
file(GLOB cppunit_src src/cppunit/*.cpp)
list(FILTER cppunit_src EXCLUDE REGEX "(DllMain|UnixDynamicLibraryManager|ShlDynamicLibraryManager|BeOsDynamicLibraryManager)\\.cpp$")
add_library(cppunit STATIC ${cppunit_src})
target_include_directories(cppunit PUBLIC include)
target_compile_definitions(cppunit PRIVATE _CRT_SECURE_NO_WARNINGS)
install(TARGETS cppunit ARCHIVE DESTINATION lib)
install(DIRECTORY include/cppunit DESTINATION include FILES_MATCHING PATTERN "*.h")
