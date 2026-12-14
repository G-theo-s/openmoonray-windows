# B007: see building/MAINTAINERS.md#b007 (Ptex support and version boundary).

set(_ptex_post "")
if(WIN32)
    # B049: see building/MAINTAINERS.md#b049 (Ptex installs its DLL into lib).
    set(_ptex_post POST_INSTALL ${CMAKE_COMMAND} -DPREFIX=${MOONRAY_PREFIX} -DPATTERN=Ptex.dll -P
                   ${MOONRAY_BUILDING_DIR}/patches/windows/dlls-to-bin.cmake
    )
endif()

moonray_cmake_dep(
    ptex
    GIT_REPOSITORY https://github.com/wdas/ptex.git
    GIT_TAG v${PTEX_VERSION}
    CMAKE_ARGS -DPTEX_VER=v${PTEX_VERSION} -DPTEX_BUILD_SHARED_LIBS=ON -DPTEX_BUILD_STATIC_LIBS=OFF
               -DPTEX_BUILD_DOCS=OFF -DBUILD_TESTING=OFF
    ${_ptex_post}
    ARTIFACTS include/Ptexture.h include/PtexVersion.h lib/libPtex.*
              lib/cmake/Ptex/ptex-config.cmake
)
