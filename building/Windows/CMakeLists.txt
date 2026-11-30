# Copyright 2026 theo-s | Gramoria
# SPDX-License-Identifier: Apache-2.0

# These ExternalProject targets download, build and install the MoonRay dependencies on Windows, and the
# tools the MoonRay build uses (clang-cl, ISPC, WinFlexBison). Every download is pinned to a SHA-256.
# The targets are chained so that they run one after another. Run from a "x64 Native Tools Command
# Prompt for VS 2022": the dependencies are built with MSVC.

cmake_minimum_required(VERSION 3.24)
project(openmoonray_third_party LANGUAGES C CXX)

include(ExternalProject)
cmake_policy(SET CMP0135 NEW)

if(NOT MSVC)
    message(FATAL_ERROR "Configure this from a x64 Native Tools Command Prompt for VS 2022 (MSVC)")
endif()

file(REAL_PATH "${CMAKE_SOURCE_DIR}/../../.." rootDir)
set(InstallRoot "${rootDir}/installs" CACHE PATH "Install root for the dependencies")
set(ArchiveDir "" CACHE PATH "Optional folder of already downloaded archives, used instead of downloading")
set(PythonRoot "" CACHE PATH "Python 3.13 installation (python.org); found from the py launcher when empty")
set(THIS_DIR "${CMAKE_CURRENT_SOURCE_DIR}")

include(ProcessorCount)
ProcessorCount(cores)
if(cores EQUAL 0)
    set(cores 4)
endif()
set(Jobs ${cores} CACHE STRING "Parallel jobs per package build")
set(N ${Jobs})

# Python 3.13 with its headers and import libraries: Boost.Python and scene_rdl2's Python bindings
# build against it, and the bundled Python tools take tkinter from it.
if(NOT PythonRoot)
    execute_process(COMMAND py -3.13 -c "import sys; print(sys.base_prefix)"
        OUTPUT_VARIABLE PythonRoot OUTPUT_STRIP_TRAILING_WHITESPACE ERROR_QUIET)
endif()
file(TO_CMAKE_PATH "${PythonRoot}" PythonRoot)
if(NOT EXISTS "${PythonRoot}/libs/python313.lib")
    message(FATAL_ERROR "Python 3.13 from python.org is needed; install it, or set PythonRoot")
endif()

# URL of an archive: the copy in ArchiveDir when there is one, else the download
function(omr_url var file url)
    if(ArchiveDir AND EXISTS "${ArchiveDir}/${file}")
        set(${var} "${ArchiveDir}/${file}" PARENT_SCOPE)
    else()
        set(${var} "${url}" PARENT_SCOPE)
    endif()
endfunction()

set(common_cmake_args
    -DCMAKE_BUILD_TYPE=Release
    -DCMAKE_C_COMPILER=cl
    -DCMAKE_CXX_COMPILER=cl
    -DCMAKE_INSTALL_PREFIX=${InstallRoot}
    -DCMAKE_PREFIX_PATH=${InstallRoot}
    -DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreadedDLL
    -DCMAKE_POLICY_DEFAULT_CMP0074=NEW
    -DCMAKE_POLICY_DEFAULT_CMP0091=NEW
    -DCMAKE_POLICY_VERSION_MINIMUM=3.5
    -DCMAKE_CXX_STANDARD=17
    -DBUILD_SHARED_LIBS=ON
    -Wno-dev)

# omr_cmake_package(<name> <file> <url> <sha256> [SOURCE_SUBDIR dir] [ARGS ...]): one CMake package,
# built after the previous one
set(CHAIN "")
function(omr_cmake_package name file url hash)
    cmake_parse_arguments(P "" "SOURCE_SUBDIR" "ARGS" ${ARGN})
    omr_url(src ${file} ${url})
    set(subdir "")
    if(P_SOURCE_SUBDIR)
        set(subdir SOURCE_SUBDIR ${P_SOURCE_SUBDIR})
    endif()
    ExternalProject_Add(${name}
        URL ${src}
        URL_HASH SHA256=${hash}
        DOWNLOAD_NAME ${file}
        ${subdir}
        CMAKE_ARGS ${common_cmake_args} ${P_ARGS}
        BUILD_COMMAND ${CMAKE_COMMAND} --build <BINARY_DIR> --config Release --parallel ${N}
        DEPENDS ${CHAIN})
    set(CHAIN ${name} PARENT_SCOPE)
endfunction()

# ------------------------------------------------------------------------------------------------
# Tools for the MoonRay build

omr_url(src clang+llvm-20.1.8-x86_64-pc-windows-msvc.tar.xz
    https://github.com/llvm/llvm-project/releases/download/llvmorg-20.1.8/clang%2Bllvm-20.1.8-x86_64-pc-windows-msvc.tar.xz)
ExternalProject_Add(LLVM
    URL ${src}
    URL_HASH SHA256=f229769f11d6a6edc8ada599c0cda964b7dee6ab1a08c6cf9dd7f513e85b107f
    CONFIGURE_COMMAND ""
    BUILD_COMMAND ""
    INSTALL_COMMAND ${CMAKE_COMMAND} -E copy_directory <SOURCE_DIR> ${InstallRoot}/llvm)
set(CHAIN LLVM)

# ISPC opens files with the 260-character path limit unless its executable declares long paths; the
# manifest does that (it takes effect where Windows long paths are enabled)
omr_url(src ispc-v1.21.1-windows.zip https://github.com/ispc/ispc/releases/download/v1.21.1/ispc-v1.21.1-windows.zip)
ExternalProject_Add(ISPC
    URL ${src}
    URL_HASH SHA256=406ebdf2a062a58922e05e504885401e5e920e5560c681b815e6650e03076b06
    CONFIGURE_COMMAND ""
    BUILD_COMMAND mt.exe -nologo -manifest ${THIS_DIR}/longpath.manifest -outputresource:<SOURCE_DIR>/bin/ispc.exe$<SEMICOLON>1
    INSTALL_COMMAND ${CMAKE_COMMAND} -E copy <SOURCE_DIR>/bin/ispc.exe ${InstallRoot}/bin/ispc.exe
    DEPENDS ${CHAIN})
set(CHAIN ISPC)

omr_url(src win_flex_bison-2.5.25.zip https://github.com/lexxmark/winflexbison/releases/download/v2.5.25/win_flex_bison-2.5.25.zip)
ExternalProject_Add(WinFlexBison
    URL ${src}
    URL_HASH SHA256=8d324b62be33604b2c45ad1dd34ab93d722534448f55a16ca7292de32b6ac135
    CONFIGURE_COMMAND ""
    BUILD_COMMAND ""
    INSTALL_COMMAND ${CMAKE_COMMAND} -E copy_directory <SOURCE_DIR> ${InstallRoot}/bin
    DEPENDS ${CHAIN})
set(CHAIN WinFlexBison)

# Python: a copy of the build's Python 3.13, and the embeddable package the release bundles
ExternalProject_Add(Python
    DOWNLOAD_COMMAND ""
    CONFIGURE_COMMAND ""
    BUILD_COMMAND ""
    INSTALL_COMMAND ${CMAKE_COMMAND} -E copy_directory ${PythonRoot} ${InstallRoot}/python
    DEPENDS ${CHAIN})
set(CHAIN Python)

omr_url(src python-3.13.12-embed-amd64.zip https://www.python.org/ftp/python/3.13.12/python-3.13.12-embed-amd64.zip)
ExternalProject_Add(PythonEmbed
    URL ${src}
    URL_HASH SHA256=76f238f606250c87c6beac75dccd35ee99070a13490555936abb6cb64ecce3d0
    DOWNLOAD_NO_EXTRACT ON
    CONFIGURE_COMMAND ""
    BUILD_COMMAND ""
    INSTALL_COMMAND ${CMAKE_COMMAND} -E copy <DOWNLOADED_FILE> ${InstallRoot}/python-embed.zip
    DEPENDS ${CHAIN})
set(CHAIN PythonEmbed)

# ------------------------------------------------------------------------------------------------
# Libraries

omr_cmake_package(ZLIB zlib-1.3.2.tar.gz
    https://codeload.github.com/madler/zlib/tar.gz/refs/tags/v1.3.2
    b99a0b86c0ba9360ec7e78c4f1e43b1cbdf1e6936c8fa0f6835c0cd694a495a1
    ARGS -DZLIB_BUILD_EXAMPLES=OFF -DZLIB_BUILD_TESTING=OFF)

# Boost: its own build system, with Boost.Python for the Python 3.13 above
omr_url(src boost-1.85.0.tar.gz https://archives.boost.io/release/1.85.0/source/boost_1_85_0.tar.gz)
file(TO_NATIVE_PATH "${InstallRoot}" installRootNative)
ExternalProject_Add(Boost
    URL ${src}
    URL_HASH SHA256=be0d91732d5b0cc6fbb275c7939974457e79b54d6f07ce2e3dfdd68bef883b0b
    DOWNLOAD_NAME boost-1.85.0.tar.gz
    BUILD_IN_SOURCE ON
    CONFIGURE_COMMAND ${CMAKE_COMMAND} -DSOURCE_DIR=<SOURCE_DIR> -DPYTHON_ROOT=${InstallRoot}/python
        -P ${THIS_DIR}/boost_configure.cmake
    BUILD_COMMAND <SOURCE_DIR>/b2.exe toolset=msvc-14.3 address-model=64 architecture=x86 link=shared
        runtime-link=shared variant=release threading=multi --layout=system -j${N} -d0
        --prefix=${installRootNative} --build-dir=<BINARY_DIR>
        --with-filesystem --with-system --with-program_options --with-regex --with-date_time
        --with-chrono --with-thread --with-atomic --with-iostreams --with-python install
    INSTALL_COMMAND ""
    DEPENDS ${CHAIN})
set(CHAIN Boost)

omr_cmake_package(TBB onetbb-2022.1.0.tar.gz
    https://codeload.github.com/uxlfoundation/oneTBB/tar.gz/refs/tags/v2022.1.0
    ed067603ece0dc832d2881ba5c516625ac2522c665d95f767ef6304e34f961b5
    ARGS -DTBB_TEST=OFF -DTBB_STRICT=OFF -DTBB_EXAMPLES=OFF)

omr_cmake_package(Imath imath-3.1.12.tar.gz
    https://codeload.github.com/AcademySoftwareFoundation/Imath/tar.gz/refs/tags/v3.1.12
    8a1bc258f3149b5729c2f4f8ffd337c0e57f09096e4ba9784329f40c4a9035da
    ARGS -DBUILD_TESTING=OFF -DPYTHON=OFF)
# Imath exports /EHsc to every language, which ISPC rejects: limit it to C++
ExternalProject_Add_Step(Imath limit_ehsc
    COMMAND ${CMAKE_COMMAND} -DFILE=${InstallRoot}/lib/cmake/Imath/ImathTargets.cmake
        -P ${THIS_DIR}/imath_ehsc.cmake
    DEPENDEES install)

omr_cmake_package(libdeflate libdeflate-1.24.tar.gz
    https://codeload.github.com/ebiggers/libdeflate/tar.gz/refs/tags/v1.24
    ad8d3723d0065c4723ab738be9723f2ff1cb0f1571e8bfcf0301ff9661f475e8
    ARGS -DLIBDEFLATE_BUILD_GZIP=OFF -DLIBDEFLATE_BUILD_TESTS=OFF -DLIBDEFLATE_BUILD_STATIC_LIB=OFF)

omr_cmake_package(OpenEXR openexr-3.4.16.tar.gz
    https://codeload.github.com/AcademySoftwareFoundation/openexr/tar.gz/refs/tags/v3.4.16
    ce9e77b8d5ab5a7329c8bba784144b5e3e733c22affb943c7af69f24fdb9634f
    ARGS -DBUILD_TESTING=OFF -DOPENEXR_BUILD_TOOLS=OFF -DOPENEXR_INSTALL_EXAMPLES=OFF
        -DOPENEXR_BUILD_EXAMPLES=OFF -DOPENEXR_FORCE_INTERNAL_DEFLATE=OFF -DOPENEXR_FORCE_INTERNAL_IMATH=OFF
        -DOPENEXR_BUILD_DOCS=OFF)

omr_cmake_package(PNG libpng-1.6.59.tar.gz
    https://codeload.github.com/pnggroup/libpng/tar.gz/refs/tags/v1.6.59
    2540302a1844ad2b2b501977abecfa850f265f97b78f065a712ab4074a89f5b5
    ARGS -DPNG_TESTS=OFF -DPNG_TOOLS=OFF -DPNG_STATIC=OFF)

omr_cmake_package(JPEG libjpeg-turbo-3.0.4.tar.gz
    https://codeload.github.com/libjpeg-turbo/libjpeg-turbo/tar.gz/refs/tags/3.0.4
    0270f9496ad6d69e743f1e7b9e3e9398f5b4d606b6a47744df4b73df50f62e38
    ARGS -DWITH_SIMD=OFF -DENABLE_STATIC=OFF -DWITH_TURBOJPEG=OFF)

omr_cmake_package(TIFF libtiff-4.7.0.tar.gz
    https://download.osgeo.org/libtiff/tiff-4.7.0.tar.gz
    67160e3457365ab96c5b3286a0903aa6e78bdc44c4bc737d2e486bcecb6ba976
    ARGS -Dtiff-tools=OFF -Dtiff-tests=OFF -Dtiff-contrib=OFF -Dtiff-docs=OFF -Dwebp=OFF -Djbig=OFF
        -Dlerc=OFF -Dlzma=OFF -Dzstd=OFF)

omr_cmake_package(Expat expat-2.6.4.tar.gz
    https://codeload.github.com/libexpat/libexpat/tar.gz/refs/tags/R_2_6_4
    372b18f6527d162fa9658f1c74d22a37429b82d822f5a1e1fc7e00f6045a06a2
    SOURCE_SUBDIR expat
    ARGS -DEXPAT_BUILD_TESTS=OFF -DEXPAT_BUILD_TOOLS=OFF -DEXPAT_BUILD_EXAMPLES=OFF -DEXPAT_BUILD_DOCS=OFF
        -DEXPAT_SHARED_LIBS=OFF -DEXPAT_MSVC_STATIC_CRT=OFF)

omr_cmake_package(yaml-cpp yaml-cpp-0.8.0.tar.gz
    https://codeload.github.com/jbeder/yaml-cpp/tar.gz/refs/tags/0.8.0
    fbe74bbdcee21d656715688706da3c8becfd946d92cd44705cc6098bb23b3a16
    ARGS -DBUILD_SHARED_LIBS=OFF -DYAML_CPP_BUILD_TESTS=OFF -DYAML_CPP_BUILD_TOOLS=OFF
        -DYAML_BUILD_SHARED_LIBS=OFF -DYAML_MSVC_SHARED_RT=ON)

omr_cmake_package(pystring pystring-1.1.5.tar.gz
    https://codeload.github.com/imageworks/pystring/tar.gz/refs/tags/v1.1.5
    63c30c251b8017c897bd923826f400aee1d6e4f1c22ffbbd2104f150522a2040
    ARGS -DBUILD_SHARED_LIBS=OFF)

omr_cmake_package(minizip-ng minizip-ng-4.0.10.tar.gz
    https://codeload.github.com/zlib-ng/minizip-ng/tar.gz/refs/tags/4.0.10
    c362e35ee973fa7be58cc5e38a4a6c23cc8f7e652555daf4f115a9eb2d3a6be7
    ARGS -DBUILD_SHARED_LIBS=OFF -DMZ_COMPAT=OFF -DMZ_ZLIB=ON -DMZ_BZIP2=OFF -DMZ_LZMA=OFF -DMZ_ZSTD=OFF
        -DMZ_OPENSSL=OFF -DMZ_LIBBSD=OFF -DMZ_ICONV=OFF -DMZ_FETCH_LIBS=OFF -DMZ_PKCRYPT=OFF -DMZ_WZAES=OFF)

omr_cmake_package(OpenColorIO opencolorio-2.5.2.tar.gz
    https://codeload.github.com/AcademySoftwareFoundation/OpenColorIO/tar.gz/refs/tags/v2.5.2
    722601e01b78b7a12da4829cb450674935f404b0e508f3f20046fa77570e3272
    ARGS -DOCIO_BUILD_APPS=OFF -DOCIO_BUILD_TESTS=OFF -DOCIO_BUILD_GPU_TESTS=OFF -DOCIO_BUILD_PYTHON=OFF
        -DOCIO_BUILD_DOCS=OFF -DOCIO_BUILD_OPENFX=OFF -DOCIO_INSTALL_EXT_PACKAGES=NONE)

omr_cmake_package(fmt fmt-11.2.0.tar.gz
    https://codeload.github.com/fmtlib/fmt/tar.gz/refs/tags/11.2.0
    bc23066d87ab3168f27cef3e97d545fa63314f5c79df5ea444d41d56f962c6af
    ARGS -DFMT_TEST=OFF -DFMT_DOC=OFF)

omr_cmake_package(robin-map robin-map-1.3.0.tar.gz
    https://codeload.github.com/Tessil/robin-map/tar.gz/refs/tags/v1.3.0
    a8424ad3b0affd4c57ed26f0f3d8a29604f0e1f2ef2089f497f614b1c94c7236)

omr_cmake_package(Freetype freetype-2.13.3.tar.gz
    https://download.savannah.gnu.org/releases/freetype/freetype-2.13.3.tar.gz
    5c3a8e78f7b24c20b25b54ee575d6daa40007a5f4eea2845861c3409b3021747
    ARGS -DFT_DISABLE_HARFBUZZ=ON -DFT_DISABLE_BROTLI=ON -DFT_DISABLE_BZIP2=ON -DFT_DISABLE_PNG=ON
        -DFT_REQUIRE_ZLIB=ON)

omr_cmake_package(OpenImageIO openimageio-2.5.18.0.tar.gz
    https://codeload.github.com/AcademySoftwareFoundation/OpenImageIO/tar.gz/refs/tags/v2.5.18.0
    f57481435cec18633d3eba9b2e8c483fc1df6f0a01c5c9f98cbae6d1c52928e5
    ARGS -DOIIO_BUILD_TESTS=OFF -DOIIO_BUILD_TOOLS=ON -DUSE_PYTHON=OFF -DUSE_QT=OFF -DUSE_OPENGL=OFF
        -DUSE_FFMPEG=OFF -DUSE_OPENVDB=OFF -DUSE_PTEX=OFF -DUSE_LIBRAW=OFF -DUSE_OPENCV=OFF -DUSE_DCMTK=OFF
        -DUSE_GIF=OFF -DUSE_WEBP=OFF -DUSE_LIBHEIF=OFF -DUSE_OPENJPEG=OFF -DUSE_FREETYPE=OFF -DUSE_JXL=OFF
        -DUSE_LIBUHDR=OFF -DOIIO_INTERNALIZE_FMT=ON -DBUILD_DOCS=OFF -DINSTALL_DOCS=OFF -DSTOP_ON_WARNING=OFF
        -DOpenImageIO_BUILD_MISSING_DEPS=none -DOIIO_DOWNLOAD_MISSING_TESTDATA=OFF
        "-DCMAKE_CXX_FLAGS=/DWIN32 /D_WINDOWS /EHsc /utf-8")

omr_cmake_package(Blosc c-blosc-1.21.6.tar.gz
    https://codeload.github.com/Blosc/c-blosc/tar.gz/refs/tags/v1.21.6
    9fcd60301aae28f97f1301b735f966cc19e7c49b6b4321b839b4579a0c156f38
    ARGS -DBUILD_TESTS=OFF -DBUILD_BENCHMARKS=OFF -DBUILD_FUZZERS=OFF -DPREFER_EXTERNAL_ZLIB=ON
        -DBUILD_STATIC=OFF)

omr_cmake_package(OpenVDB openvdb-13.1.0.tar.gz
    https://codeload.github.com/AcademySoftwareFoundation/openvdb/tar.gz/refs/tags/v13.1.0
    21659ef2330a06805519dd8d4369375f181a0dfee205b0180da69b4edd3329ae
    ARGS -DOPENVDB_BUILD_BINARIES=OFF -DOPENVDB_BUILD_UNITTESTS=OFF -DOPENVDB_BUILD_PYTHON_MODULE=OFF
        -DOPENVDB_CORE_STATIC=OFF -DOPENVDB_CORE_SHARED=ON -DUSE_BLOSC=ON -DUSE_ZLIB=ON
        -DUSE_EXPLICIT_INSTANTIATION=OFF -DOPENVDB_BUILD_NANOVDB=OFF)

omr_cmake_package(Embree embree-4.3.3.tar.gz
    https://codeload.github.com/RenderKit/embree/tar.gz/refs/tags/v4.3.3
    8a3bc3c3e21aa209d9861a28f8ba93b2f82ed0dc93341dddac09f1f03c36ef2d
    ARGS -DEMBREE_TUTORIALS=OFF -DEMBREE_TESTING_INSTALL_TESTS=OFF -DEMBREE_ISPC_SUPPORT=ON
        -DEMBREE_ISPC_EXECUTABLE=${InstallRoot}/bin/ispc.exe -DEMBREE_TASKING_SYSTEM=TBB
        -DEMBREE_MAX_ISA=AVX2 -DEMBREE_STATIC_LIB=OFF)

omr_cmake_package(OpenImageDenoise oidn-2.3.3.src.tar.gz
    https://github.com/RenderKit/oidn/releases/download/v2.3.3/oidn-2.3.3.src.tar.gz
    ccf221535b4007607fb53d3ff5afa74de25413bb8ef5d03d215f46c7cc2f96cf
    ARGS -DOIDN_APPS=OFF -DOIDN_DEVICE_CPU=ON -DOIDN_DEVICE_CUDA=OFF -DOIDN_DEVICE_SYCL=OFF
        -DOIDN_DEVICE_HIP=OFF -DOIDN_DEVICE_METAL=OFF -DISPC_EXECUTABLE=${InstallRoot}/bin/ispc.exe)

omr_cmake_package(OpenSubdiv opensubdiv-3.6.1.tar.gz
    https://codeload.github.com/PixarAnimationStudios/OpenSubdiv/tar.gz/refs/tags/v3_6_1
    e9d99a480d80e999667643747c76eb0138d36c418fc154fd71b4bd65be103d52
    ARGS -DNO_EXAMPLES=ON -DNO_TUTORIALS=ON -DNO_REGRESSION=ON -DNO_DOC=ON -DNO_TESTS=ON -DNO_GLTESTS=ON
        -DNO_OPENGL=ON -DNO_GLEW=ON -DNO_GLFW=ON -DNO_DX=ON -DNO_CUDA=ON -DNO_OPENCL=ON -DNO_PTEX=ON
        -DNO_OMP=ON -DNO_METAL=ON -DNO_TBB=OFF -DTBB_LOCATION=${InstallRoot})

omr_cmake_package(MaterialX materialx-1.39.5.tar.gz
    https://codeload.github.com/AcademySoftwareFoundation/MaterialX/tar.gz/refs/tags/v1.39.5
    c0d739b70a36f6f72888a0e8e66db5c83ae87c40737cc9b51c108166804f3a3b
    ARGS -DMATERIALX_BUILD_TESTS=OFF -DMATERIALX_BUILD_PYTHON=OFF -DMATERIALX_BUILD_VIEWER=OFF
        -DMATERIALX_BUILD_GRAPH_EDITOR=OFF -DMATERIALX_BUILD_SHARED_LIBS=ON -DMATERIALX_BUILD_RENDER=OFF
        -DMATERIALX_INSTALL_PYTHON=OFF)

omr_cmake_package(USD openusd-26.05.tar.gz
    https://codeload.github.com/PixarAnimationStudios/OpenUSD/tar.gz/refs/tags/v26.05
    bf514f62ac9508d3c5b121dc1107f3b29bf3c954473b9b0bf8324b7cf04c64c1
    ARGS -DPXR_ENABLE_PYTHON_SUPPORT=OFF -DPXR_BUILD_IMAGING=ON -DPXR_BUILD_USD_IMAGING=ON
        -DPXR_BUILD_USDVIEW=OFF -DPXR_ENABLE_GL_SUPPORT=OFF -DPXR_BUILD_GPU_SUPPORT=OFF
        -DPXR_ENABLE_VULKAN_SUPPORT=OFF -DPXR_ENABLE_MATERIALX_SUPPORT=ON -DPXR_ENABLE_OPENVDB_SUPPORT=OFF
        -DPXR_ENABLE_PTEX_SUPPORT=OFF -DPXR_BUILD_OPENIMAGEIO_PLUGIN=OFF -DPXR_BUILD_TESTS=OFF
        -DPXR_BUILD_EXAMPLES=OFF -DPXR_BUILD_TUTORIALS=OFF -DPXR_BUILD_DOCUMENTATION=OFF
        -DPXR_BUILD_HTML_DOCUMENTATION=OFF -DPXR_BUILD_EMBREE_PLUGIN=OFF -DPXR_BUILD_PRMAN_PLUGIN=OFF
        -DPXR_BUILD_ALEMBIC_PLUGIN=OFF -DPXR_BUILD_DRACO_PLUGIN=OFF)

omr_cmake_package(Log4cplus log4cplus-2.1.2.tar.gz
    https://github.com/log4cplus/log4cplus/releases/download/REL_2_1_2/log4cplus-2.1.2.tar.gz
    e2673815ea34886f29b2213fff19cc1a6707a7e65099927a19ea49b4eb018822
    ARGS -DLOG4CPLUS_BUILD_TESTING=OFF -DLOG4CPLUS_BUILD_LOGGINGSERVER=OFF -DUNICODE=OFF
        -DLOG4CPLUS_ENABLE_DECORATED_LIBRARY_NAME=OFF -DWITH_UNIT_TESTS=OFF)

omr_cmake_package(JsonCpp jsoncpp-1.9.6.tar.gz
    https://codeload.github.com/open-source-parsers/jsoncpp/tar.gz/refs/tags/1.9.6
    f93b6dd7ce796b13d02c108bc9f79812245a82e577581c4c9aabe57075c90ea2
    ARGS -DJSONCPP_WITH_TESTS=OFF -DJSONCPP_WITH_POST_BUILD_UNITTEST=OFF -DBUILD_STATIC_LIBS=OFF
        -DBUILD_OBJECT_LIBS=OFF)

# Lua and CppUnit ship no CMake build: this folder provides one for each
omr_url(src lua-5.4.6.tar.gz https://www.lua.org/ftp/lua-5.4.6.tar.gz)
ExternalProject_Add(Lua
    URL ${src}
    URL_HASH SHA256=7d5ea1b9cb6aa0b59ca3dde1c6adcb57ef83a1ba8e5432c0ecd06bf439b3ad88
    DOWNLOAD_NAME lua-5.4.6.tar.gz
    PATCH_COMMAND ${CMAKE_COMMAND} -E copy ${THIS_DIR}/lua/CMakeLists.txt <SOURCE_DIR>/CMakeLists.txt
    CMAKE_ARGS ${common_cmake_args}
    DEPENDS ${CHAIN})
set(CHAIN Lua)

omr_url(src cppunit-1.15.1.tar.gz https://dev-www.libreoffice.org/src/cppunit-1.15.1.tar.gz)
ExternalProject_Add(CppUnit
    URL ${src}
    URL_HASH SHA256=89c5c6665337f56fd2db36bc3805a5619709d51fb136e51937072f63fcc717a7
    DOWNLOAD_NAME cppunit-1.15.1.tar.gz
    PATCH_COMMAND ${CMAKE_COMMAND} -E copy ${THIS_DIR}/cppunit/CMakeLists.txt <SOURCE_DIR>/CMakeLists.txt
    CMAKE_ARGS ${common_cmake_args} -DBUILD_SHARED_LIBS=OFF
    DEPENDS ${CHAIN})
set(CHAIN CppUnit)

omr_url(src random123-1.14.0.tar.gz https://codeload.github.com/DEShawResearch/random123/tar.gz/refs/tags/v1.14.0)
ExternalProject_Add(Random123
    URL ${src}
    URL_HASH SHA256=effafd8656b18030b2a5b995cd3650c51a7c45052e6e1c21e48b9fa7a59d926e
    DOWNLOAD_NAME random123-1.14.0.tar.gz
    CONFIGURE_COMMAND ""
    BUILD_COMMAND ""
    INSTALL_COMMAND ${CMAKE_COMMAND} -E copy_directory <SOURCE_DIR>/include/Random123 ${InstallRoot}/include/Random123
    DEPENDS ${CHAIN})
set(CHAIN Random123)

omr_cmake_package(CURL curl-8.19.0.tar.gz
    https://curl.se/download/curl-8.19.0.tar.gz
    2a2c11db4c122691aa23b4363befda1bfd801770bfebf41e1d21cee4f2ab0f71
    ARGS -DBUILD_CURL_EXE=OFF -DBUILD_TESTING=OFF -DCURL_USE_SCHANNEL=ON -DCURL_USE_LIBPSL=OFF
        -DUSE_LIBIDN2=OFF -DCURL_ZLIB=ON -DCURL_USE_LIBSSH2=OFF -DBUILD_LIBCURL_DOCS=OFF
        -DBUILD_MISC_DOCS=OFF -DENABLE_CURL_MANUAL=OFF -DCURL_BROTLI=OFF -DCURL_ZSTD=OFF -DUSE_NGHTTP2=OFF
        -DBUILD_STATIC_LIBS=OFF)

# libmicrohttpd builds with its own Visual Studio project
omr_url(src libmicrohttpd-1.0.1.tar.gz https://ftp.gnu.org/gnu/libmicrohttpd/libmicrohttpd-1.0.1.tar.gz)
ExternalProject_Add(Microhttpd
    URL ${src}
    URL_HASH SHA256=a89e09fc9b4de34dde19f4fcb4faaa1ce10299b9908db1132bbfa1de47882b94
    DOWNLOAD_NAME libmicrohttpd-1.0.1.tar.gz
    BUILD_IN_SOURCE ON
    CONFIGURE_COMMAND ""
    BUILD_COMMAND msbuild <SOURCE_DIR>/w32/VS2022/libmicrohttpd.vcxproj /m /nologo /v:minimal
        /p:Configuration=Release-dll /p:Platform=x64 /p:PlatformToolset=v143
        /p:WindowsTargetPlatformVersion=10.0
    INSTALL_COMMAND ${CMAKE_COMMAND} -DSOURCE_DIR=<SOURCE_DIR> -DPREFIX=${InstallRoot}
        -P ${THIS_DIR}/microhttpd_install.cmake
    DEPENDS ${CHAIN})
set(CHAIN Microhttpd)

# OptiX 7.6 headers (NVIDIA's public SDK headers) for XPU mode and the OptiX denoiser
omr_url(src optix-dev-7.6.0.tar.gz https://codeload.github.com/NVIDIA/optix-dev/tar.gz/refs/tags/v7.6.0)
ExternalProject_Add(OptiX
    URL ${src}
    URL_HASH SHA256=4fe1e047d0e80980e57c469e3491f88cd3c3b735462b35cb3a0c2797a751fb1e
    DOWNLOAD_NAME optix-dev-7.6.0.tar.gz
    CONFIGURE_COMMAND ""
    BUILD_COMMAND ""
    INSTALL_COMMAND ${CMAKE_COMMAND} -E copy_directory <SOURCE_DIR>/include ${InstallRoot}/optix/include
    DEPENDS ${CHAIN})
set(CHAIN OptiX)

# moonray_gui: GLFW (static) and the ImGui sources it compiles in
omr_cmake_package(GLFW glfw-3.4.zip
    https://github.com/glfw/glfw/releases/download/3.4/glfw-3.4.zip
    b5ec004b2712fd08e8861dc271428f048775200a2df719ccf575143ba749a3e9
    ARGS -DBUILD_SHARED_LIBS=OFF -DGLFW_BUILD_EXAMPLES=OFF -DGLFW_BUILD_TESTS=OFF -DGLFW_BUILD_DOCS=OFF
        -DGLFW_INSTALL=ON)

omr_url(src imgui-v1.92.6.tar.gz https://github.com/ocornut/imgui/archive/refs/tags/v1.92.6.tar.gz)
ExternalProject_Add(ImGui
    URL ${src}
    URL_HASH SHA256=5b17c01f69545bde732b14936d89ce0f508adb83e8b56fa82448371845172bc3
    DOWNLOAD_NAME imgui-v1.92.6.tar.gz
    CONFIGURE_COMMAND ""
    BUILD_COMMAND ""
    INSTALL_COMMAND ${CMAKE_COMMAND} -E copy_directory <SOURCE_DIR> ${InstallRoot}/src/imgui
    DEPENDS ${CHAIN})
set(CHAIN ImGui)

# Qt 5.15.2 for arras_render: the prebuilt MSVC 2019 modules from the Qt archive (dynamically linked, LGPL)
set(qtRepo https://download.qt.io/online/qtsdkrepository/windows_x86/desktop/qt5_5152)
set(qtVersion 5.15.2-0-202011130602)
omr_url(src qtbase-Windows-Windows_10-MSVC2019-Windows-Windows_10-X86_64.7z
    ${qtRepo}/qt.qt5.5152.win64_msvc2019_64/${qtVersion}qtbase-Windows-Windows_10-MSVC2019-Windows-Windows_10-X86_64.7z)
ExternalProject_Add(QtBase
    URL ${src}
    URL_HASH SHA256=e563de40230295841c2eece26e347de709edc4bf035515cc239cae3c994c9af6
    CONFIGURE_COMMAND ""
    BUILD_COMMAND ""
    INSTALL_COMMAND ${CMAKE_COMMAND} -E copy_directory <SOURCE_DIR>/msvc2019_64 ${InstallRoot}/qt5
    DEPENDS ${CHAIN})
omr_url(src qtscript-Windows-Windows_10-MSVC2019-Windows-Windows_10-X86_64.7z
    ${qtRepo}/qt.qt5.5152.qtscript.win64_msvc2019_64/${qtVersion}qtscript-Windows-Windows_10-MSVC2019-Windows-Windows_10-X86_64.7z)
ExternalProject_Add(QtScript
    URL ${src}
    URL_HASH SHA256=4bf6c4c26e659cc0ba0302e511b3b43923634c2013eea71f24d385506c7dc06e
    CONFIGURE_COMMAND ""
    BUILD_COMMAND ""
    INSTALL_COMMAND ${CMAKE_COMMAND} -E copy_directory <SOURCE_DIR>/msvc2019_64 ${InstallRoot}/qt5
    DEPENDS QtBase)
