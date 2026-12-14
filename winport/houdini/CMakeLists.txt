# Copyright 2026 theo-s | Gramoria
# SPDX-License-Identifier: Apache-2.0
#
# MoonRay for one Houdini version: the Hydra render delegate and the Sdr plugins, built against that
# Houdini's USD, TBB and Python and an installed MoonRay core, then the Houdini package (shader nodes,
# Solaris nodes, shelf, USD schema). Configure with a preset from CMakePresets.json in this folder.

cmake_minimum_required(VERSION 3.24)
project(moonray_houdini LANGUAGES NONE)

include(ExternalProject)

get_filename_component(OMR_SOURCE "${CMAKE_CURRENT_SOURCE_DIR}/../.." ABSOLUTE)
set(OMR_WINPORT "${OMR_SOURCE}/winport")

set(HOUDINI_VERSION "" CACHE STRING "Houdini major.minor version to build for, e.g. 22.0")
set(HOUDINI_INSTALL_DIR "" CACHE PATH "Houdini install folder (found from the registry when empty)")
set(MOONRAY_ROOT "" CACHE PATH "The installed MoonRay core (winport/core)")
set(OMR_DEPS_ROOT "" CACHE PATH "The dependency install the core was built with")
foreach(var HOUDINI_VERSION MOONRAY_ROOT OMR_DEPS_ROOT)
    if(NOT ${var})
        message(FATAL_ERROR "${var} is not set")
    endif()
endforeach()
if(MOONRAY_USE_OPTIX AND NOT EXISTS "$ENV{OPTIX_ROOT}/include/optix.h")
    message(FATAL_ERROR "OPTIX_ROOT='$ENV{OPTIX_ROOT}' has no include/optix.h: set it to the OptiX SDK folder the core was built with")
endif()

# supported.json: the Houdini builds this release supports
file(READ "${OMR_WINPORT}/supported.json" supported)
string(JSON hCount LENGTH "${supported}" houdini)
set(minBuild "")
math(EXPR hLast "${hCount} - 1")
foreach(i RANGE ${hLast})
    string(JSON v GET "${supported}" houdini ${i} version)
    if(v STREQUAL HOUDINI_VERSION)
        string(JSON minBuild GET "${supported}" houdini ${i} min_build)
        string(JSON pyVersion GET "${supported}" houdini ${i} python)
    endif()
endforeach()
if(NOT minBuild)
    message(FATAL_ERROR "Houdini ${HOUDINI_VERSION} is not listed in winport/supported.json")
endif()

# the newest installed build of this version, from the keys the Houdini installer writes
if(NOT HOUDINI_INSTALL_DIR)
    cmake_host_system_information(RESULT keys QUERY WINDOWS_REGISTRY
        "HKLM/SOFTWARE/Side Effects Software" SUBKEYS)
    set(best "")
    foreach(key IN LISTS keys)
        if(key MATCHES "^Houdini (${HOUDINI_VERSION}\\.[0-9]+)$")
            set(build "${CMAKE_MATCH_1}")
            if(build VERSION_GREATER_EQUAL minBuild AND (NOT best OR build VERSION_GREATER best))
                set(best "${build}")
            endif()
        endif()
    endforeach()
    if(NOT best)
        message(FATAL_ERROR "No Houdini ${HOUDINI_VERSION} build ${minBuild} or later found; set HOUDINI_INSTALL_DIR")
    endif()
    cmake_host_system_information(RESULT HOUDINI_INSTALL_DIR QUERY WINDOWS_REGISTRY
        "HKLM/SOFTWARE/Side Effects Software/Houdini ${best}" VALUE InstallPath)
endif()
file(TO_CMAKE_PATH "${HOUDINI_INSTALL_DIR}" HFS)

file(STRINGS "${HFS}/toolkit/include/SYS/SYS_Version.h" fullLine REGEX "define SYS_VERSION_FULL ")
string(REGEX MATCH "[0-9]+\\.[0-9]+\\.[0-9]+" houdiniBuild "${fullLine}")
if(houdiniBuild VERSION_LESS minBuild)
    message(FATAL_ERROR "Houdini ${houdiniBuild} is older than the supported ${minBuild}")
endif()
# Houdini ships several Pythons; the plugins build against its default one, listed in supported.json
string(REPLACE "3." "" pyMinor "${pyVersion}")
set(pyDir "${HFS}/python3${pyMinor}")
if(NOT EXISTS "${pyDir}/include/pyconfig.h")
    message(FATAL_ERROR "Python ${pyVersion} not found in ${HFS}")
endif()
message(STATUS "Houdini ${houdiniBuild} (${HFS}), Python ${pyVersion}")

set(HOUDINI_BUILD "${houdiniBuild}" CACHE INTERNAL "")
set(HOUDINI_PYTHON_VERSION "${pyVersion}" CACHE INTERNAL "")

# the two repositories, each configured as its own project, as on Linux
set(common
    -G ${CMAKE_GENERATOR}
    -DCMAKE_MAKE_PROGRAM=${CMAKE_MAKE_PROGRAM}
    -DCMAKE_BUILD_TYPE=Release
    -DCMAKE_C_COMPILER=clang-cl
    -DCMAKE_CXX_COMPILER=clang-cl
    -DCMAKE_ISPC_COMPILER=${CMAKE_ISPC_COMPILER}
    -DCMAKE_INSTALL_PREFIX=${CMAKE_INSTALL_PREFIX}
    "-DCMAKE_PREFIX_PATH=${OMR_DEPS_ROOT}|${MOONRAY_ROOT}|${CMAKE_INSTALL_PREFIX}"
    "-DCMAKE_MODULE_PATH=${OMR_WINPORT}/cmake/host|${OMR_WINPORT}/cmake|${OMR_SOURCE}/cmake_modules/cmake|${OMR_SOURCE}/rats/cmake"
    -DCMAKE_PROJECT_INCLUDE_BEFORE=${OMR_WINPORT}/cmake/winport_prelude.cmake
    -DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreadedDLL
    -DCMAKE_POLICY_DEFAULT_CMP0074=NEW
    -DCMAKE_POLICY_DEFAULT_CMP0091=NEW
    -DBUILD_TESTING=OFF
    -DPYTHON_EXECUTABLE=${pyDir}/python.exe
    -DPython_EXECUTABLE=${pyDir}/python.exe
    -DPython_ROOT_DIR=${pyDir}
    -Dpxr_DIR=${OMR_WINPORT}/cmake/host
    -DOMR_HOST_PXR_INCLUDE=${HFS}/toolkit/include
    -DOMR_HOST_PXR_LIBDIR=${HFS}/custom/houdini/dsolib
    -DOMR_HOST_PXR_LIB_PREFIX=libpxr_
    -DOMR_HOST_PYTHON_INCLUDE=${pyDir}/include
    -DOMR_HOST_PYTHON_LIB=${pyDir}/libs/python3${pyMinor}.lib
    -DOMR_HOST_VULKAN_INCLUDE=${HFS}/toolkit/include
    -DOMR_HOST_VULKAN_LIB=${HFS}/custom/houdini/dsolib
    -DHDMOONRAY_BUILD_ARRAS=ON
    -DMOONRAY_USE_OPTIX=${MOONRAY_USE_OPTIX}
    -Wno-dev)

ExternalProject_Add(moonray_sdr_plugins
    SOURCE_DIR ${OMR_SOURCE}/moonray/hydra/moonray_sdr_plugins
    BINARY_DIR ${CMAKE_BINARY_DIR}/sdr
    CMAKE_ARGS ${common}
    LIST_SEPARATOR |
    BUILD_ALWAYS ON
    USES_TERMINAL_BUILD ON)

ExternalProject_Add(hdMoonray
    SOURCE_DIR ${OMR_SOURCE}/moonray/hydra/hdMoonray
    BINARY_DIR ${CMAKE_BINARY_DIR}/hd
    CMAKE_ARGS ${common}
    LIST_SEPARATOR |
    DEPENDS moonray_sdr_plugins
    BUILD_ALWAYS ON
    USES_TERMINAL_BUILD ON)

# the Houdini package: generated shader and Solaris nodes, the shelf, the USD schema, the package file
add_custom_target(houdini_package ALL
    COMMAND ${CMAKE_COMMAND}
        -DOMR_SOURCE=${OMR_SOURCE}
        -DHFS=${HFS}
        -DHOUDINI_BUILD=${houdiniBuild}
        -DPYTHON_VERSION=${pyVersion}
        -DMOONRAY_ROOT=${MOONRAY_ROOT}
        -DPREFIX=${CMAKE_INSTALL_PREFIX}
        -DWORK=${CMAKE_BINARY_DIR}/package
        -P ${CMAKE_CURRENT_SOURCE_DIR}/package_houdini.cmake
    DEPENDS hdMoonray
    USES_TERMINAL
    VERBATIM)
