# Copyright 2026 theo-s | Gramoria
# SPDX-License-Identifier: Apache-2.0
# libatomic is GCC's runtime for non-lock-free atomics; the MSVC runtime covers std::atomic itself.
# On Windows (this module is first on CMAKE_MODULE_PATH) Libatomic::Libatomic is an empty target.
# Elsewhere the upstream cmake_modules/FindLibatomic.cmake is used unchanged.
if(WIN32)
    if(NOT TARGET Libatomic::Libatomic)
        add_library(Libatomic::Libatomic INTERFACE IMPORTED GLOBAL)
    endif()
    set(Libatomic_FOUND TRUE)
    set(LIBATOMIC_FOUND TRUE)
else()
    set(_saved_module_path "${CMAKE_MODULE_PATH}")
    list(REMOVE_ITEM CMAKE_MODULE_PATH "${CMAKE_CURRENT_LIST_DIR}")
    find_package(Libatomic ${Libatomic_FIND_VERSION} MODULE)
    set(CMAKE_MODULE_PATH "${_saved_module_path}")
endif()
