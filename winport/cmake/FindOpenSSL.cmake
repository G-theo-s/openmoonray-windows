# Copyright 2026 theo-s | Gramoria
# SPDX-License-Identifier: Apache-2.0
# On Windows, MoonRay only needs SHA-1 from OpenSSL (scene_rdl2 grid_util). This module (first on
# CMAKE_MODULE_PATH) provides OpenSSL::SSL / OpenSSL::Crypto as winport's small SHA-1 library
# instead of requiring a full OpenSSL build. Elsewhere it defers to CMake's own FindOpenSSL.
if(WIN32)
    if(NOT TARGET winport_openssl_sha1)
        set(_wp "${CMAKE_CURRENT_LIST_DIR}/../compat/openssl_sha1")
        add_library(winport_openssl_sha1 STATIC "${_wp}/sha1.cc")
        target_include_directories(winport_openssl_sha1 PUBLIC
            "$<BUILD_INTERFACE:${_wp}/include>" "$<INSTALL_INTERFACE:include/winport_sha1>")
        set_target_properties(winport_openssl_sha1 PROPERTIES POSITION_INDEPENDENT_CODE ON)
        install(TARGETS winport_openssl_sha1 EXPORT ${PROJECT_NAME}Targets ARCHIVE DESTINATION lib)
        install(DIRECTORY "${_wp}/include/" DESTINATION include/winport_sha1)
    endif()
    if(NOT TARGET OpenSSL::Crypto)
        add_library(OpenSSL::Crypto INTERFACE IMPORTED GLOBAL)
        set_target_properties(OpenSSL::Crypto PROPERTIES INTERFACE_LINK_LIBRARIES winport_openssl_sha1)
    endif()
    if(NOT TARGET OpenSSL::SSL)
        add_library(OpenSSL::SSL INTERFACE IMPORTED GLOBAL)
        set_target_properties(OpenSSL::SSL PROPERTIES INTERFACE_LINK_LIBRARIES winport_openssl_sha1)
    endif()
    set(OPENSSL_FOUND TRUE)
    set(OpenSSL_FOUND TRUE)
    set(OPENSSL_VERSION "winport-sha1")
else()
    set(_saved_module_path "${CMAKE_MODULE_PATH}")
    list(REMOVE_ITEM CMAKE_MODULE_PATH "${CMAKE_CURRENT_LIST_DIR}")
    include(${CMAKE_ROOT}/Modules/FindOpenSSL.cmake)
    set(CMAKE_MODULE_PATH "${_saved_module_path}")
endif()
