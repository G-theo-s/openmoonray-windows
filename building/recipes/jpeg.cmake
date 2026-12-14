# B016: see building/MAINTAINERS.md#b016 (profile-owned JPEG for OIIO/libtiff).
# B014: see building/MAINTAINERS.md#b014 (shared library without TurboJPEG API).

set(_jpeg_platform "")
if(WIN32)
    # B045: see building/MAINTAINERS.md#b045 (the SIMD code needs NASM, not part of the toolchain).
    set(_jpeg_platform -DWITH_SIMD=OFF)
endif()

moonray_cmake_dep(
    jpeg GIT_REPOSITORY https://github.com/libjpeg-turbo/libjpeg-turbo.git GIT_TAG ${JPEG_VERSION}
    CMAKE_ARGS -DENABLE_STATIC=OFF -DENABLE_SHARED=ON -DWITH_TURBOJPEG=OFF ${_jpeg_platform}
    ARTIFACTS lib/libjpeg.*
)
