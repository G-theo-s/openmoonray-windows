# Copyright 2026 theo-s | Gramoria
# SPDX-License-Identifier: Apache-2.0
#
# MoonRay's Hydra delegate without a DCC: an OpenUSD build with GPU imaging, usdview and MaterialX, built on
# the dependency install the MoonRay core was built with, then the Sdr plugins and hdMoonray against it.
# Standalone tools (usdview, lookdev editors) run on this, the way the Houdini layer runs on Houdini's USD.
# Configure with a preset from CMakePresets.json in this folder.

cmake_minimum_required(VERSION 3.24)
project(moonray_standalone LANGUAGES NONE)

include(ExternalProject)

get_filename_component(OMR_SOURCE "${CMAKE_CURRENT_SOURCE_DIR}/../.." ABSOLUTE)
set(OMR_WINPORT "${OMR_SOURCE}/winport")

set(MOONRAY_ROOT "" CACHE PATH "The installed MoonRay core")
set(OMR_DEPS_ROOT "" CACHE PATH "The dependency install the core was built with")
set(MOONRAY_PROFILE_FILE "vfx2026.cmake" CACHE STRING "The superbuild profile the core was built with")
option(MOONRAY_USE_OPTIX "The core was built with XPU (CUDA/OptiX)" OFF)
foreach(var MOONRAY_ROOT OMR_DEPS_ROOT)
    if(NOT ${var})
        message(FATAL_ERROR "${var} is not set")
    endif()
endforeach()
if(MOONRAY_USE_OPTIX AND NOT EXISTS "$ENV{OPTIX_ROOT}/include/optix.h")
    message(FATAL_ERROR "OPTIX_ROOT='$ENV{OPTIX_ROOT}' has no include/optix.h: set it to the OptiX SDK folder the core was built with")
endif()

# the core's own pins (OpenUSD, Vulkan), so this USD matches the one MoonRay's tools were built with;
# a core built without the superbuild passes OPENUSD_GIT_TAG and VULKAN_VERSION instead
set(profile "${OMR_SOURCE}/building/profiles/${MOONRAY_PROFILE_FILE}")
if(EXISTS "${profile}" AND NOT OPENUSD_GIT_TAG)
    include("${profile}")
endif()
foreach(var OPENUSD_GIT_TAG VULKAN_VERSION)
    if(NOT ${var})
        message(FATAL_ERROR "${var} is not set (no superbuild profile at ${profile})")
    endif()
endforeach()
# the version OpenUSD's build_usd.py builds for this USD, or the one the core's dependencies carry
set(MATERIALX_VERSION 1.39.4 CACHE STRING "MaterialX version")
set(PYSIDE6_VERSION 6.8.3)          # usdview's Qt binding
set(PYOPENGL_VERSION 3.1.10)        # usdview's OpenGL binding

set(OMR_PYTHON "${OMR_DEPS_ROOT}/python/python.exe" CACHE FILEPATH "The Python the core was built with")
set(OMR_WINFLEXBISON "${OMR_DEPS_ROOT}/tools/winflexbison" CACHE PATH "WinFlexBison folder")
set(python "${OMR_PYTHON}")
if(NOT EXISTS "${python}")
    message(FATAL_ERROR "No Python at ${python}")
endif()
get_filename_component(python_root "${python}" DIRECTORY)
# The Python packages this layer adds (PySide6, PyOpenGL, MaterialX) go into one relocatable folder.
set(site "${CMAKE_INSTALL_PREFIX}/python")
set(with_site ${CMAKE_COMMAND} -E env PYTHONPATH=${site})

set(deps_common
    -DCMAKE_BUILD_TYPE=Release
    -DCMAKE_C_COMPILER=cl
    -DCMAKE_CXX_COMPILER=cl
    -DCMAKE_INSTALL_PREFIX=${CMAKE_INSTALL_PREFIX}
    "-DCMAKE_PREFIX_PATH=${OMR_DEPS_ROOT}|${CMAKE_INSTALL_PREFIX}"
    -DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreadedDLL
    -DCMAKE_POLICY_DEFAULT_CMP0074=NEW
    -DCMAKE_POLICY_DEFAULT_CMP0091=NEW
    -Wno-dev)

ExternalProject_Add(python_packages
    DOWNLOAD_COMMAND ""
    CONFIGURE_COMMAND ""
    BUILD_COMMAND ""
    INSTALL_COMMAND ${python} -m pip install --disable-pip-version-check --no-warn-script-location
        --upgrade --target ${site}
        PySide6-Essentials==${PYSIDE6_VERSION} PyOpenGL==${PYOPENGL_VERSION})

# hdMoonray asks for Vulkan with USD 25.05 or later; the headers and the loader satisfy it
ExternalProject_Add(vulkan_headers
    GIT_REPOSITORY https://github.com/KhronosGroup/Vulkan-Headers.git
    GIT_TAG v${VULKAN_VERSION}
    GIT_SHALLOW ON
    CMAKE_ARGS ${deps_common}
    LIST_SEPARATOR |)

ExternalProject_Add(vulkan_loader
    GIT_REPOSITORY https://github.com/KhronosGroup/Vulkan-Loader.git
    GIT_TAG v${VULKAN_VERSION}
    GIT_SHALLOW ON
    CMAKE_ARGS ${deps_common} -DBUILD_TESTS=OFF -DVULKAN_HEADERS_INSTALL_DIR=${CMAKE_INSTALL_PREFIX}
    LIST_SEPARATOR |
    DEPENDS vulkan_headers)

# MaterialX's own pip install step is off: its Python package is installed into the site folder instead.
# The MSL generator stays on: hdSt's precompiled header includes its headers on every platform.
ExternalProject_Add(materialx
    GIT_REPOSITORY https://github.com/AcademySoftwareFoundation/MaterialX.git
    GIT_TAG v${MATERIALX_VERSION}
    GIT_SHALLOW ON
    CMAKE_ARGS ${deps_common}
        -DMATERIALX_BUILD_SHARED_LIBS=ON
        -DMATERIALX_BUILD_PYTHON=ON
        -DMATERIALX_PYTHON_EXECUTABLE=${python}
        -DMATERIALX_INSTALL_PYTHON=OFF
        -DMATERIALX_BUILD_GEN_MDL=OFF
        -DMATERIALX_BUILD_GEN_MSL=ON
        -DMATERIALX_BUILD_TESTS=OFF
        -DMATERIALX_BUILD_USE_CCACHE=OFF
    LIST_SEPARATOR |
    DEPENDS python_packages)

# Storm needs OpenSubdiv's GPU library; a dependency install built for rendering only has the CPU one.
# This one (same version, static) serves USD's imaging; the core keeps its own.
set(usd_depends materialx python_packages)
set(opensubdiv_dir "")
if(NOT EXISTS "${OMR_DEPS_ROOT}/lib/osdGPU.lib")
    set(OPENSUBDIV_VERSION 3.6.1 CACHE STRING "OpenSubdiv version, the one the core was built with")
    string(REPLACE "." "_" osd_tag "v${OPENSUBDIV_VERSION}")
    ExternalProject_Add(opensubdiv
        GIT_REPOSITORY https://github.com/PixarAnimationStudios/OpenSubdiv.git
        GIT_TAG ${osd_tag}
        GIT_SHALLOW ON
        CMAKE_ARGS ${deps_common}
            -DNO_EXAMPLES=ON -DNO_TUTORIALS=ON -DNO_REGRESSION=ON -DNO_TESTS=ON -DNO_DOC=ON
            -DNO_GLFW=ON -DNO_PTEX=ON -DNO_OMP=ON -DNO_CUDA=ON -DNO_OPENCL=ON -DNO_DX=ON -DNO_METAL=ON
            -DNO_OPENGL=OFF -DTBB_DIR=${OMR_DEPS_ROOT}/lib/cmake/TBB
        LIST_SEPARATOR |)
    list(APPEND usd_depends opensubdiv)
    set(opensubdiv_dir -DOpenSubdiv_DIR=${CMAKE_INSTALL_PREFIX}/lib/cmake/OpenSubdiv)
endif()

if(EXISTS "${OMR_DEPS_ROOT}/include/Ptexture.h")
    set(ptex ON)
else()
    set(ptex OFF)
endif()

# The core's USD (building/recipes/openusd.cmake) plus GPU imaging, usdview and MaterialX.
# usdview's build compiles its .ui files with pyside6-uic, and its configure step imports PySide6
# and PyOpenGL, so both run with the site folder on PYTHONPATH.
ExternalProject_Add(openusd
    GIT_REPOSITORY https://github.com/PixarAnimationStudios/OpenUSD.git
    GIT_TAG ${OPENUSD_GIT_TAG}
    GIT_SHALLOW ON
    CMAKE_COMMAND ${with_site} ${CMAKE_COMMAND}
    CMAKE_ARGS ${deps_common}
        -DPXR_ENABLE_PYTHON_SUPPORT=ON
        -DPython3_EXECUTABLE=${python}
        -DPXR_BUILD_TESTS=OFF
        -DPXR_BUILD_EXAMPLES=OFF
        -DPXR_BUILD_TUTORIALS=OFF
        -DPXR_BUILD_USD_TOOLS=ON
        -DPXR_BUILD_IMAGING=ON
        -DPXR_BUILD_USD_IMAGING=ON
        -DPXR_BUILD_GPU_SUPPORT=ON
        -DPXR_BUILD_USDVIEW=ON
        -DPYSIDEUICBINARY=${site}/bin/pyside6-uic.exe
        -DPXR_ENABLE_MATERIALX_SUPPORT=ON
        -DMaterialX_DIR=${CMAKE_INSTALL_PREFIX}/lib/cmake/MaterialX
        -DPXR_ENABLE_PTEX_SUPPORT=${ptex}
        -DPTEX_LOCATION=${OMR_DEPS_ROOT}
        -DPXR_ENABLE_OPENVDB_SUPPORT=OFF
        -DPXR_ENABLE_VULKAN_SUPPORT=OFF
        -DPXR_ENABLE_METAL_SUPPORT=OFF
        -DBoost_ROOT=${OMR_DEPS_ROOT}
        -DTBB_DIR=${OMR_DEPS_ROOT}/lib/cmake/TBB
        -DOpenImageIO_ROOT=${OMR_DEPS_ROOT}
        -DOpenColorIO_ROOT=${OMR_DEPS_ROOT}
        ${opensubdiv_dir}
    BUILD_COMMAND ${with_site} ${CMAKE_COMMAND} --build <BINARY_DIR>
    LIST_SEPARATOR |
    DEPENDS ${usd_depends}
    USES_TERMINAL_BUILD ON)

# the two MoonRay projects, configured as on Linux, against the USD above
set(moonray_common
    -DCMAKE_BUILD_TYPE=Release
    -DCMAKE_C_COMPILER=clang-cl
    -DCMAKE_CXX_COMPILER=clang-cl
    -DCMAKE_ISPC_COMPILER=${CMAKE_ISPC_COMPILER}
    -DCMAKE_INSTALL_PREFIX=${CMAKE_INSTALL_PREFIX}
    "-DCMAKE_PREFIX_PATH=${CMAKE_INSTALL_PREFIX}|${OMR_DEPS_ROOT}|${MOONRAY_ROOT}"
    "-DCMAKE_MODULE_PATH=${OMR_WINPORT}/cmake|${OMR_SOURCE}/cmake_modules/cmake|${OMR_SOURCE}/rats/cmake"
    -DCMAKE_PROJECT_INCLUDE_BEFORE=${OMR_WINPORT}/cmake/winport_prelude.cmake
    -DCMAKE_PROJECT_INCLUDE=${CMAKE_CURRENT_SOURCE_DIR}/layer_headers_first.cmake
    -DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreadedDLL
    # moonray_sdr_plugins has no cmake_minimum_required, so it runs with old policies; USD's config
    # needs CMP0012 (if(ON) is true) to find its Python
    -DCMAKE_POLICY_DEFAULT_CMP0012=NEW
    -DCMAKE_POLICY_DEFAULT_CMP0074=NEW
    -DCMAKE_POLICY_DEFAULT_CMP0091=NEW
    -DBUILD_TESTING=OFF
    -DPYTHON_EXECUTABLE=${python}
    -DPython_EXECUTABLE=${python}
    # USD's config asks for Python3 Development only, which ignores the interpreter and searches the
    # registry; both lookups are kept to the core's own Python
    -DPython_ROOT_DIR=${python_root}
    -DPython3_ROOT_DIR=${python_root}
    -DPython_FIND_REGISTRY=NEVER
    -DPython3_FIND_REGISTRY=NEVER
    -DPython_FIND_STRATEGY=LOCATION
    -DPython3_FIND_STRATEGY=LOCATION
    -Dpxr_DIR=${CMAKE_INSTALL_PREFIX}
    -DVulkan_INCLUDE_DIR=${CMAKE_INSTALL_PREFIX}/include
    -DVulkan_LIBRARY=${CMAKE_INSTALL_PREFIX}/lib/vulkan-1.lib
    # MoonRay's package config asks for bison and flex
    -DBISON_EXECUTABLE=${OMR_WINFLEXBISON}/win_bison.exe
    -DFLEX_EXECUTABLE=${OMR_WINFLEXBISON}/win_flex.exe
    -DHDMOONRAY_BUILD_ARRAS=ON
    -DMOONRAY_USE_OPTIX=${MOONRAY_USE_OPTIX}
    -Wno-dev)

ExternalProject_Add(moonray_sdr_plugins
    SOURCE_DIR ${OMR_SOURCE}/moonray/hydra/moonray_sdr_plugins
    BINARY_DIR ${CMAKE_BINARY_DIR}/sdr
    CMAKE_ARGS ${moonray_common}
    LIST_SEPARATOR |
    DEPENDS openusd
    BUILD_ALWAYS ON
    USES_TERMINAL_BUILD ON)

ExternalProject_Add(hdMoonray
    SOURCE_DIR ${OMR_SOURCE}/moonray/hydra/hdMoonray
    BINARY_DIR ${CMAKE_BINARY_DIR}/hd
    CMAKE_ARGS ${moonray_common}
    LIST_SEPARATOR |
    DEPENDS moonray_sdr_plugins vulkan_loader
    BUILD_ALWAYS ON
    USES_TERMINAL_BUILD ON)

# the MoonrayLightFilter / MoonrayMeshLight prim types, generated with the layer's USD
add_custom_target(usd_schema ALL
    COMMAND ${CMAKE_COMMAND} -E env "OMR_DLL_PATH=${OMR_DEPS_ROOT}/bin"
        ${python} ${CMAKE_CURRENT_SOURCE_DIR}/run_on_layer.py ${CMAKE_INSTALL_PREFIX}
        ${OMR_WINPORT}/usdMoonray/make_schema.py ${CMAKE_INSTALL_PREFIX}/plugin/pxr/usdMoonray
    VERBATIM)
add_dependencies(usd_schema hdMoonray)
