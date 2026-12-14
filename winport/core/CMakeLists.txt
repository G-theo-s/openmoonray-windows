# Copyright 2026 theo-s | Gramoria
# SPDX-License-Identifier: Apache-2.0
#
# The MoonRay core as the installer ships it: the superbuild's MoonRay, plus the MaterialX shaders,
# arras_render (Qt 5) and a bundled Python for the Python tools. It is built on the dependencies a
# superbuild profile installed (building/Windows/README.md), through that profile's root preset.
# Configure with a preset from CMakePresets.json in this folder.

cmake_minimum_required(VERSION 3.24)
project(moonray_core LANGUAGES NONE)

include(ExternalProject)

get_filename_component(OMR_SOURCE "${CMAKE_CURRENT_SOURCE_DIR}/../.." ABSOLUTE)

set(MOONRAY_WORK_ROOT "" CACHE PATH "The superbuild's work root")
set(MOONRAY_PROFILE "windows-vfx2026-xpu" CACHE STRING "The superbuild profile to build on")
set(MOONRAY_GUI_IMGUI_SOURCE_DIR "" CACHE PATH "ImGui sources for moonray_gui (downloaded when empty)")
if(NOT MOONRAY_WORK_ROOT)
    message(FATAL_ERROR "MOONRAY_WORK_ROOT is not set")
endif()
file(TO_CMAKE_PATH "${MOONRAY_WORK_ROOT}" work)
set(deps "${work}/install/${MOONRAY_PROFILE}-deps")
if(NOT EXISTS "${work}/context/${MOONRAY_PROFILE}/moonray-context.cmake" OR NOT IS_DIRECTORY "${deps}")
    message(FATAL_ERROR "No ${MOONRAY_PROFILE} superbuild in ${work}: build it first (building/Windows/README.md)")
endif()

# Qt 5.15.2 for arras_render: the prebuilt MSVC 2019 modules from the Qt archive (dynamically linked, LGPL)
set(qt_url https://download.qt.io/online/qtsdkrepository/windows_x86/desktop/qt5_5152)
set(qt_version 5.15.2-0-202011130602)
set(qt_package Windows-Windows_10-MSVC2019-Windows-Windows_10-X86_64.7z)
set(qt "${CMAKE_BINARY_DIR}/qt5")
ExternalProject_Add(qtbase
    URL ${qt_url}/qt.qt5.5152.win64_msvc2019_64/${qt_version}qtbase-${qt_package}
    URL_HASH SHA256=e563de40230295841c2eece26e347de709edc4bf035515cc239cae3c994c9af6
    DOWNLOAD_DIR ${work}/downloads
    DOWNLOAD_NAME qtbase-${qt_package}
    CONFIGURE_COMMAND ""
    BUILD_COMMAND ""
    INSTALL_COMMAND ${CMAKE_COMMAND} -E copy_directory <SOURCE_DIR>/msvc2019_64 ${qt})
ExternalProject_Add(qtscript
    URL ${qt_url}/qt.qt5.5152.qtscript.win64_msvc2019_64/${qt_version}qtscript-${qt_package}
    URL_HASH SHA256=4bf6c4c26e659cc0ba0302e511b3b43923634c2013eea71f24d385506c7dc06e
    DOWNLOAD_DIR ${work}/downloads
    DOWNLOAD_NAME qtscript-${qt_package}
    CONFIGURE_COMMAND ""
    BUILD_COMMAND ""
    INSTALL_COMMAND ${CMAKE_COMMAND} -E copy_directory <SOURCE_DIR>/msvc2019_64 ${qt}
    DEPENDS qtbase)

# the Python the installed tools run on; the superbuild's own Python builds the modules
set(python_embed python-3.13.12-embed-amd64.zip)
ExternalProject_Add(python_embed
    URL https://www.python.org/ftp/python/3.13.12/${python_embed}
    URL_HASH SHA256=76f238f606250c87c6beac75dccd35ee99070a13490555936abb6cb64ecce3d0
    DOWNLOAD_DIR ${work}/downloads
    DOWNLOAD_NO_EXTRACT ON
    CONFIGURE_COMMAND ""
    BUILD_COMMAND ""
    INSTALL_COMMAND "")

ExternalProject_Add(moonray
    DOWNLOAD_COMMAND ""
    SOURCE_DIR ${OMR_SOURCE}
    BINARY_DIR ${CMAKE_BINARY_DIR}/moonray
    CONFIGURE_COMMAND ${CMAKE_COMMAND} -E env MOONRAY_WORK_ROOT=${work}
        ${CMAKE_COMMAND} -S <SOURCE_DIR> -B <BINARY_DIR> --preset ${MOONRAY_PROFILE}-release
        -DCMAKE_INSTALL_PREFIX=${CMAKE_INSTALL_PREFIX}
        -DBUILD_TESTING=OFF
        -DBUILD_MATERIALX_SHADERS=ON
        -DBUILD_QT_APPS=OFF
        -DBUILD_ARRAS_RENDER=ON
        -DQt5_DIR=${qt}/lib/cmake/Qt5
        -DMOONRAY_GUI_IMGUI_SOURCE_DIR=${MOONRAY_GUI_IMGUI_SOURCE_DIR}
        -DOMR_WINPORT_RELEASE=ON
        -DOMR_DEPS_ROOT=${deps}
        -DOMR_PYTHON_EMBED_ZIP=${work}/downloads/${python_embed}
    # the shader descriptions are written by tools of this build, which load the dependencies' DLLs
    BUILD_COMMAND ${CMAKE_COMMAND} -E env --modify PATH=path_list_prepend:${deps}/bin
        ${CMAKE_COMMAND} --build <BINARY_DIR>
    INSTALL_COMMAND ${CMAKE_COMMAND} --install <BINARY_DIR>
    DEPENDS qtscript python_embed
    BUILD_ALWAYS ON
    USES_TERMINAL_BUILD ON)
