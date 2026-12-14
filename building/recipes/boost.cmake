# B015: see building/MAINTAINERS.md#b015 (b2 Python selection and combined install).
# B014: see building/MAINTAINERS.md#b014 (exclude optional host libraries).
# B041: see building/MAINTAINERS.md#b041 (Windows: MSVC toolset, bootstrap.bat).

string(REGEX MATCH "^[0-9]+\\.[0-9]+" _python_mm ${PYTHON_VERSION})
string(REPLACE "." "_" _boost_underscored ${BOOST_VERSION})
set(_python ${MOONRAY_PYTHON_EXECUTABLE})
set(_boost_jam ${CMAKE_BINARY_DIR}/boost-user-config.jam)
if(WIN32)
    # MSVC_TOOLSET_VERSION 143 is b2's msvc-14.3.
    string(REGEX REPLACE "([0-9])$" ".\\1" _toolset_version ${MSVC_TOOLSET_VERSION})
    set(_toolset msvc)
    set(_python_include ${MOONRAY_PYTHON_ROOT}/include)
    set(_python_libs ${MOONRAY_PYTHON_ROOT}/libs)
    file(TO_CMAKE_PATH "$ENV{VCINSTALLDIR}/Auxiliary/Build/vcvarsall.bat" _vcvarsall)
    set(_compiler_options " : <setup>\"${_vcvarsall}\"")
    # bootstrap.bat locates the compiler with vswhere, which the VS prompt does not put on PATH.
    # Its project-config.jam declares the same msvc version as the user config below, which
    # b2 rejects, so it is removed.
    set(_programfiles_x86 "ProgramFiles(x86)")
    file(TO_CMAKE_PATH "$ENV{${_programfiles_x86}}/Microsoft Visual Studio/Installer" _vswhere_dir)
    set(_bootstrap ${CMAKE_COMMAND} -E env --modify "PATH=path_list_append:${_vswhere_dir}" cmd /c
                   bootstrap.bat vc${MSVC_TOOLSET_VERSION}
        COMMAND ${CMAKE_COMMAND} -E rm -f project-config.jam
    )
    # b2 asks Python for numpy: only the profile's own packages count, not the user's.
    set(_b2 ${CMAKE_COMMAND} -E env PYTHONNOUSERSITE=1 <SOURCE_DIR>/b2.exe)
    # The Windows bootstrap does not record the prefix, and its default layout decorates names.
    set(_b2_platform address-model=64 architecture=x86 runtime-link=shared --layout=system
                     --prefix=${MOONRAY_PREFIX}
    )
    # B049: see building/MAINTAINERS.md#b049 (b2 installs DLLs into lib).
    set(_boost_post POST_INSTALL ${CMAKE_COMMAND} -DPREFIX=${MOONRAY_PREFIX} -DPATTERN=boost_*.dll -P
                    ${MOONRAY_BUILDING_DIR}/patches/windows/dlls-to-bin.cmake
    )
else()
    if(APPLE)
        set(_toolset clang)
    else()
        set(_toolset gcc)
    endif()
    set(_toolset_version ${CMAKE_CXX_COMPILER_VERSION})
    set(_python_include ${MOONRAY_PREFIX}/include/python${_python_mm})
    set(_python_libs ${MOONRAY_PREFIX}/lib)
    set(_compiler_options "")
    set(_bootstrap ./bootstrap.sh --prefix=${MOONRAY_PREFIX} --with-toolset=${_toolset}
                   --with-python=${_python}
    )
    set(_b2 ./b2)
    set(_b2_platform "")
    set(_boost_post "")
endif()

# Select the configured compiler rather than b2's default toolset from PATH.
file(
    WRITE ${_boost_jam}
    "using ${_toolset} : ${_toolset_version} : \"${CMAKE_CXX_COMPILER}\"${_compiler_options} ;\n"
    "using python : ${_python_mm} : \"${_python}\" : \"${_python_include}\" : \"${_python_libs}\" ;\n"
)

# b2 builds and installs in one step, so INSTALL_COMMAND does nothing.
# --disable-icu, NO_ZSTD and NO_LZMA stop Boost linking host libraries (ICU, zstd, lzma).
moonray_make_dep(
    boost
    URL https://archives.boost.io/release/${BOOST_VERSION}/source/boost_${_boost_underscored}.tar.gz
    SHA256 ${BOOST_SHA256}
    DEPENDS python
    CONFIGURE_COMMAND ${_bootstrap}
    BUILD_COMMAND
        ${_b2}
        install
        -j${MOONRAY_JOBS}
        --user-config=${_boost_jam}
        variant=release
        toolset=${_toolset}-${_toolset_version}
        link=shared
        threading=multi
        cxxstd=${MOONRAY_CXX_STANDARD}
        ${_b2_platform}
        --disable-icu
        -sNO_ZSTD=1
        -sNO_LZMA=1
        --with-python
        --with-filesystem
        --with-system
        --with-thread
        --with-regex
        --with-date_time
        --with-chrono
        --with-program_options
        --with-iostreams
    INSTALL_COMMAND ${CMAKE_COMMAND} -E echo "installed by b2"
    ${_boost_post}
    ARTIFACTS lib*/cmake/Boost-*/BoostConfig.cmake lib*/libboost_python*
)
