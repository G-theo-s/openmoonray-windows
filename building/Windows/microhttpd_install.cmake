# Copyright 2026 theo-s | Gramoria
# SPDX-License-Identifier: Apache-2.0
# Installs libmicrohttpd from its Visual Studio build output. Expects SOURCE_DIR and PREFIX.

file(GLOB_RECURSE built "${SOURCE_DIR}/w32/*.dll" "${SOURCE_DIR}/w32/*.lib")
list(FILTER built INCLUDE REGEX "x64")
list(FILTER built EXCLUDE REGEX "/obj/")
if(NOT built)
    message(FATAL_ERROR "no libmicrohttpd build output under ${SOURCE_DIR}/w32")
endif()
foreach(f IN LISTS built)
    if(f MATCHES "\\.dll$")
        file(COPY "${f}" DESTINATION "${PREFIX}/bin")
    else()
        file(COPY "${f}" DESTINATION "${PREFIX}/lib")
    endif()
endforeach()
file(COPY "${SOURCE_DIR}/src/include/microhttpd.h" DESTINATION "${PREFIX}/include")
