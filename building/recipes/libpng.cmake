# B016: see building/MAINTAINERS.md#b016 (profile-owned OIIO codec).
# B014: see building/MAINTAINERS.md#b014 (plain shared library, not a framework).
# Built so OpenImageIO links a profile-owned libpng instead of whatever the host provides.

if(WIN32)
    # B053: see building/MAINTAINERS.md#b053 (static libpng: DCCs load an older libpng16.dll).
    set(_libpng_link -DPNG_SHARED=OFF -DPNG_STATIC=ON)
    set(_libpng_artifacts lib/libpng16_static.lib include/png.h)
else()
    set(_libpng_link -DPNG_SHARED=ON -DPNG_STATIC=OFF)
    set(_libpng_artifacts lib/libpng16.* include/png.h)
endif()

moonray_cmake_dep(
    libpng
    GIT_REPOSITORY https://github.com/pnggroup/libpng.git
    GIT_TAG v${LIBPNG_VERSION}
    CMAKE_ARGS ${_libpng_link} -DPNG_TESTS=OFF -DPNG_TOOLS=OFF
               -DPNG_FRAMEWORK=OFF # macOS: plain lib/libpng16.dylib, not png.framework
    ARTIFACTS ${_libpng_artifacts}
)
