# Copyright Contributors to the MoonRay project.
# SPDX-License-Identifier: Apache-2.0
# https://github.com/OpenMoonRay

cmake_minimum_required (VERSION 3.23.1)

project(Arras
        VERSION 4.9.0
        LANGUAGES CXX)

set(CMAKE_INSTALL_PREFIX ${CMAKE_SOURCE_DIR}/../release)
list(APPEND CMAKE_MODULE_PATH ${CMAKE_CURRENT_SOURCE_DIR}/cmake)

set(Building_ArrasCore TRUE)

add_subdirectory(arras4_core)
if (NOT DEFINED BUILD_ARRAS_DISTRIBUTED OR BUILD_ARRAS_DISTRIBUTED)
    add_subdirectory(distributed)
endif()
if(BUILD_QT_APPS OR BUILD_ARRAS_RENDER)
    add_subdirectory(arras_render)
endif()
