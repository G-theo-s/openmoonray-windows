# Copyright 2026 theo-s | Gramoria
# SPDX-License-Identifier: Apache-2.0
# Windows version of cmake_modules/FindOpenSubDiv.cmake: OpenSubdiv only builds osdGPU when a GPU
# backend (GL/DX/CUDA/Metal) is enabled; MoonRay renders with osdCPU, so osdGPU is optional here and
# OpenSubDiv::osdGPU / OpenSubDiv::OpenSubDiv fall back to osdCPU. Elsewhere upstream's module is used.
if(NOT WIN32)
    set(_saved_module_path "${CMAKE_MODULE_PATH}")
    list(REMOVE_ITEM CMAKE_MODULE_PATH "${CMAKE_CURRENT_LIST_DIR}")
    find_package(OpenSubDiv ${OpenSubDiv_FIND_VERSION} MODULE)
    set(CMAKE_MODULE_PATH "${_saved_module_path}")
    return()
endif()

find_path(OpenSubDiv_INCLUDE_DIR NAMES version.h PATH_SUFFIXES opensubdiv
          HINTS $ENV{OPENSUBDIV_ROOT}/include $ENV{OpenSubDiv_ROOT}/include)
set(OpenSubDiv_INCLUDE_DIRS ${OpenSubDiv_INCLUDE_DIR}/..)
find_library(OpenSubDiv_CPU_LIBRARY NAMES osdCPU HINTS $ENV{OPENSUBDIV_ROOT}/lib $ENV{OpenSubDiv_ROOT}/lib)
find_library(OpenSubDiv_GPU_LIBRARY NAMES osdGPU HINTS $ENV{OPENSUBDIV_ROOT}/lib $ENV{OpenSubDiv_ROOT}/lib)
set(OpenSubDiv_LIBRARIES ${OpenSubDiv_CPU_LIBRARY})

include(FindPackageHandleStandardArgs)
find_package_handle_standard_args(OpenSubDiv REQUIRED_VARS OpenSubDiv_CPU_LIBRARY OpenSubDiv_INCLUDE_DIR)

if(OpenSubDiv_FOUND AND NOT TARGET OpenSubDiv::OpenSubDiv)
    add_library(OpenSubDiv::osdCPU UNKNOWN IMPORTED)
    set_target_properties(OpenSubDiv::osdCPU PROPERTIES
        IMPORTED_LINK_INTERFACE_LANGUAGES "CXX"
        IMPORTED_LOCATION "${OpenSubDiv_CPU_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${OpenSubDiv_INCLUDE_DIRS}")
    if(OpenSubDiv_GPU_LIBRARY)
        add_library(OpenSubDiv::osdGPU UNKNOWN IMPORTED)
        set_target_properties(OpenSubDiv::osdGPU PROPERTIES
            IMPORTED_LINK_INTERFACE_LANGUAGES "CXX"
            IMPORTED_LOCATION "${OpenSubDiv_GPU_LIBRARY}"
            INTERFACE_INCLUDE_DIRECTORIES "${OpenSubDiv_INCLUDE_DIRS}")
    else()
        add_library(OpenSubDiv::osdGPU INTERFACE IMPORTED)
        set_target_properties(OpenSubDiv::osdGPU PROPERTIES INTERFACE_LINK_LIBRARIES OpenSubDiv::osdCPU)
    endif()
    add_library(OpenSubDiv::OpenSubDiv INTERFACE IMPORTED)
    set_target_properties(OpenSubDiv::OpenSubDiv PROPERTIES INTERFACE_LINK_LIBRARIES "OpenSubDiv::osdCPU;OpenSubDiv::osdGPU")
endif()
