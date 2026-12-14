# B014: see building/MAINTAINERS.md#b014.
# --disable-https: HTTPS support would link the host's GnuTLS; MoonRay does not use it.

if(WIN32)
    # B045: see building/MAINTAINERS.md#b045 (the release's own Visual Studio project).
    file(TO_CMAKE_PATH "$ENV{VCINSTALLDIR}" _vc_dir)
    find_program(MOONRAY_MSBUILD MSBuild HINTS "${_vc_dir}/../MSBuild/Current/Bin/amd64" REQUIRED)
    moonray_make_dep(
        libmicrohttpd
        URL https://ftp.gnu.org/gnu/libmicrohttpd/libmicrohttpd-${LIBMICROHTTPD_VERSION}.tar.gz
        SHA256 ${LIBMICROHTTPD_SHA256}
        NO_CONFIGURE
        BUILD_COMMAND
            ${MOONRAY_MSBUILD} w32/VS2019/libmicrohttpd.vcxproj -m -nologo -verbosity:minimal
            -p:Configuration=Release-dll -p:Platform=x64
            -p:PlatformToolset=v${MSVC_TOOLSET_VERSION} -p:WindowsTargetPlatformVersion=10.0
        INSTALL_COMMAND ${CMAKE_COMMAND} -DSOURCE_DIR=<SOURCE_DIR> -DPREFIX=${MOONRAY_PREFIX} -P
                        ${MOONRAY_BUILDING_DIR}/patches/windows/microhttpd-install.cmake
        ARTIFACTS lib/libmicrohttpd.* include/microhttpd.h
    )
    return()
endif()

moonray_make_dep(
    libmicrohttpd
    URL https://ftp.gnu.org/gnu/libmicrohttpd/libmicrohttpd-${LIBMICROHTTPD_VERSION}.tar.gz
    SHA256 ${LIBMICROHTTPD_SHA256}
    CONFIGURE_ARGS --disable-https --disable-doc --disable-examples
    ARTIFACTS lib/libmicrohttpd.* include/microhttpd.h
)
