# B016: see building/MAINTAINERS.md#b016 (codec roots and post-install validation).
# B015: see building/MAINTAINERS.md#b015 (profile-owned Python).
# jpeg, openjpeg and ptex are explicit dependencies so OIIO uses profile-owned libraries.

set(_oiio_post ${CMAKE_COMMAND} -DPREFIX=${MOONRAY_PREFIX} -P
               ${MOONRAY_BUILDING_DIR}/cmake/verify_openimageio.cmake
)
set(_oiio_png "")
if(WIN32)
    # B053: see building/MAINTAINERS.md#b053. Names the static libpng so that an import
    # library left by an earlier shared build is never found first.
    set(_oiio_png -DPNG_LIBRARY_RELEASE=${MOONRAY_PREFIX}/lib/libpng16_static.lib
                  -DPNG_PNG_INCLUDE_DIR=${MOONRAY_PREFIX}/include
    )
endif()

# OpenJPEG is given three ways (DIR, ROOT, OPENJPEG_ROOT) because OIIO's FindOpenJPEG also
# searches fixed host paths such as /opt/local; the explicit DIR makes it use ours.
# On macOS, POST_INSTALL checks that the installed libOpenImageIO has no host dependencies.
moonray_cmake_dep(
    openimageio
    GIT_REPOSITORY https://github.com/AcademySoftwareFoundation/OpenImageIO.git
    GIT_TAG v${OPENIMAGEIO_VERSION}
    DEPENDS
        python
        boost
        imath
        openexr
        opencolorio
        libtiff
        fmt
        jpeg
        openjpeg
        libpng
        freetype
        ptex
        onetbb
    CMAKE_ARGS
        -DUSE_QT=OFF
        -DUSE_GIF=OFF
        -DUSE_LIBUHDR=OFF
        -DUSE_PYTHON=ON
        -DPython3_EXECUTABLE=${MOONRAY_PYTHON_EXECUTABLE}
        -DBoost_ROOT=${MOONRAY_PREFIX}
        -Dfmt_ROOT=${MOONRAY_PREFIX}
        -DFreeType_ROOT=${MOONRAY_PREFIX}
        -DOpenJPEG_DIR=${MOONRAY_PREFIX}/lib/cmake/OPENJPEG-2.5
        -DOpenJPEG_ROOT=${MOONRAY_PREFIX}
        -DOPENJPEG_ROOT=${MOONRAY_PREFIX}
        -DUSE_Ptex=ON
        -DPtex_ROOT=${MOONRAY_PREFIX}
        -DPTEX_LOCATION=${MOONRAY_PREFIX}
        -DOpenImageIO_REQUIRED_DEPS=Ptex
        -DOIIO_BUILD_TESTS=OFF
        -DBUILD_TESTING=OFF
        -DOpenImageIO_BUILD_MISSING_DEPS=all
        ${_oiio_png}
    POST_INSTALL ${_oiio_post}
    ARTIFACTS lib/libOpenImageIO.*
)
