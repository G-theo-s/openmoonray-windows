# Copyright 2026 theo-s | Gramoria
# SPDX-License-Identifier: Apache-2.0
# Vulkan for host layers: upstream asks for it because USD >= 25.05 imaging links Vulkan. Hosts that
# bundle it (Houdini: vulkan-1.lib + toolkit/include/vulkan) are used instead of a Vulkan SDK install.
#   OMR_HOST_VULKAN_LIB / OMR_HOST_VULKAN_INCLUDE come from build_moonray.ps1 -HostProfile.
#   OMR_HOST_VULKAN=OFF: the host's USD was built without Vulkan (Maya: OpenGL only), so there is
#   nothing to link; upstream only asks for the package, its code never uses Vulkan.
if(TARGET Vulkan::Vulkan)
    set(Vulkan_FOUND TRUE)
    return()
endif()
if(DEFINED OMR_HOST_VULKAN AND NOT OMR_HOST_VULKAN)
    add_library(Vulkan::Vulkan INTERFACE IMPORTED)
    set(Vulkan_FOUND TRUE)
    set(Vulkan_LIBRARIES "")
    set(Vulkan_INCLUDE_DIRS "")
    return()
endif()
find_library(Vulkan_LIBRARY NAMES vulkan-1 vulkan HINTS "${OMR_HOST_VULKAN_LIB}" "$ENV{VULKAN_SDK}/Lib")
find_path(Vulkan_INCLUDE_DIR vulkan/vulkan.h HINTS "${OMR_HOST_VULKAN_INCLUDE}" "$ENV{VULKAN_SDK}/Include")
include(FindPackageHandleStandardArgs)
find_package_handle_standard_args(Vulkan REQUIRED_VARS Vulkan_LIBRARY Vulkan_INCLUDE_DIR)
if(Vulkan_FOUND)
    add_library(Vulkan::Vulkan UNKNOWN IMPORTED)
    set_target_properties(Vulkan::Vulkan PROPERTIES
        IMPORTED_LOCATION "${Vulkan_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${Vulkan_INCLUDE_DIR}")
    set(Vulkan_LIBRARIES "${Vulkan_LIBRARY}")
    set(Vulkan_INCLUDE_DIRS "${Vulkan_INCLUDE_DIR}")
endif()
