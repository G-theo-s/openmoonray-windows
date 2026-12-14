# B043: see building/MAINTAINERS.md#b043 (Windows has no system zlib).
# Windows only; Linux and macOS use the host's zlib. Every other recipe depends on it there.

if(NOT WIN32)
    return()
endif()

moonray_cmake_dep(
    zlib
    GIT_REPOSITORY https://github.com/madler/zlib.git
    GIT_TAG v${ZLIB_VERSION}
    CMAKE_ARGS -DZLIB_BUILD_EXAMPLES=OFF -DZLIB_BUILD_TESTING=OFF
    ARTIFACTS lib/z.lib bin/z.dll include/zlib.h
)
