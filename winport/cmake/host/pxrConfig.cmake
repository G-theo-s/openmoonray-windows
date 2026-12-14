# Copyright 2026 theo-s | Gramoria
# SPDX-License-Identifier: Apache-2.0
# "pxr" package for a host's BUNDLED USD (Houdini, Katana...), which ship headers + import libraries
# but no pxrConfig.cmake. Creates the target names upstream hdMoonray / sdr plugins link against
# (hd, usdImaging, sdr, tf, ...): one per <prefix><name>.lib in the host's library dir. Each of them
# forwards to every host USD library - import libraries only pull in what is referenced.
# Driven by build_moonray.ps1 -HostProfile, which passes the probed profile values:
#   OMR_HOST_PXR_INCLUDE     host USD include dir
#   OMR_HOST_PXR_LIBDIR      dir holding the import libraries
#   OMR_HOST_PXR_LIB_PREFIX  library name prefix (Houdini: libpxr_)
#   OMR_HOST_PYTHON_INCLUDE  host Python include dir (USD headers include Python.h)
#   OMR_HOST_PYTHON_LIB      host Python import library
if(TARGET omr_host_pxr_all)
    set(pxr_FOUND TRUE)
    return()
endif()
foreach(_v OMR_HOST_PXR_INCLUDE OMR_HOST_PXR_LIBDIR OMR_HOST_PXR_LIB_PREFIX)
    if(NOT DEFINED ${_v})
        message(FATAL_ERROR "pxrConfig (host): ${_v} is not set - build host layers with build_moonray.ps1 -HostProfile")
    endif()
endforeach()

# Version from pxr/pxr.h (PXR_VERSION = minor * 100 + patch, e.g. 2605)
file(STRINGS "${OMR_HOST_PXR_INCLUDE}/pxr/pxr.h" _pxr_ver REGEX "^#define PXR_(MINOR|PATCH)_VERSION [0-9]+")
string(REGEX REPLACE ".*PXR_MINOR_VERSION ([0-9]+).*" "\\1" _pxr_minor "${_pxr_ver}")
string(REGEX REPLACE ".*PXR_PATCH_VERSION ([0-9]+).*" "\\1" _pxr_patch "${_pxr_ver}")
math(EXPR PXR_VERSION "${_pxr_minor} * 100 + ${_pxr_patch}")
set(PXR_INCLUDE_DIRS "${OMR_HOST_PXR_INCLUDE}")

file(GLOB _pxr_libs "${OMR_HOST_PXR_LIBDIR}/${OMR_HOST_PXR_LIB_PREFIX}*.lib")
if(NOT _pxr_libs)
    message(FATAL_ERROR "pxrConfig (host): no ${OMR_HOST_PXR_LIB_PREFIX}*.lib in ${OMR_HOST_PXR_LIBDIR}")
endif()

# The host's pxr/ headers must win over any other pxr/ on the include path. The core deps carry a
# vanilla OpenUSD of the same version and namespace: code compiled against it LINKS against the
# host's USD but sees different classes - SideFX adds HdSceneDelegate::GetDataSharingId, so every
# later virtual call landed one slot off (GetLightParamValue ran GetRenderBufferDescriptor). A
# pxr-only directory (junction to the host's pxr/) goes first for every target of this project.
set(_pxr_only "${CMAKE_BINARY_DIR}/omr_host_pxr_include")
if(NOT EXISTS "${_pxr_only}/pxr/pxr.h")
    file(MAKE_DIRECTORY "${_pxr_only}")
    include(OMR_Platform)
    omr_create_dir_link("${OMR_HOST_PXR_INCLUDE}/pxr" "${_pxr_only}/pxr")
endif()
include_directories(BEFORE "${_pxr_only}")
# Ahead of it, the compat headers: their pxr/base/arch/attributes.h extends the host's.
get_filename_component(_compat "${CMAKE_CURRENT_LIST_DIR}/../../compat/include" ABSOLUTE)
include_directories(BEFORE "${_compat}")

add_library(omr_host_pxr_all INTERFACE IMPORTED GLOBAL)
set(_pxr_names "")
foreach(_lib IN LISTS _pxr_libs)
    get_filename_component(_base "${_lib}" NAME_WE)
    string(REPLACE "${OMR_HOST_PXR_LIB_PREFIX}" "" _name "${_base}")
    add_library(omr_host_pxr_imp_${_name} UNKNOWN IMPORTED GLOBAL)
    set_target_properties(omr_host_pxr_imp_${_name} PROPERTIES IMPORTED_LOCATION "${_lib}")
    target_link_libraries(omr_host_pxr_all INTERFACE omr_host_pxr_imp_${_name})
    list(APPEND _pxr_names ${_name})
endforeach()
target_include_directories(omr_host_pxr_all INTERFACE "${OMR_HOST_PXR_INCLUDE}")
if(OMR_HOST_PYTHON_INCLUDE)
    target_include_directories(omr_host_pxr_all INTERFACE "${OMR_HOST_PYTHON_INCLUDE}")
endif()
if(OMR_HOST_PYTHON_LIB)
    target_link_libraries(omr_host_pxr_all INTERFACE "${OMR_HOST_PYTHON_LIB}")
endif()

foreach(_name IN LISTS _pxr_names)
    if(NOT TARGET ${_name})
        add_library(${_name} INTERFACE IMPORTED GLOBAL)
        target_link_libraries(${_name} INTERFACE omr_host_pxr_all)
    endif()
endforeach()

set(pxr_FOUND TRUE)
message(STATUS "pxr (host bundled): USD ${PXR_VERSION}, ${OMR_HOST_PXR_LIBDIR} (${OMR_HOST_PXR_LIB_PREFIX}*, ${_pxr_names})")
