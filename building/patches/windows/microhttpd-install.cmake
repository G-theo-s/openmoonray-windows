# Usage: cmake -DSOURCE_DIR=<libmicrohttpd source> -DPREFIX=<dir> -P microhttpd-install.cmake
# Installs libmicrohttpd's Visual Studio build output: the DLL, its import library, the header.
# B045: see building/MAINTAINERS.md#b045.

file(GLOB_RECURSE built "${SOURCE_DIR}/w32/*.dll" "${SOURCE_DIR}/w32/*.lib")
list(FILTER built INCLUDE REGEX "x64")
list(FILTER built EXCLUDE REGEX "/obj/")
if(NOT built)
    message(FATAL_ERROR "No x64 libmicrohttpd build output under ${SOURCE_DIR}/w32")
endif()
foreach(file IN LISTS built)
    if(file MATCHES "\\.dll$")
        file(COPY "${file}" DESTINATION "${PREFIX}/bin")
    else()
        file(COPY "${file}" DESTINATION "${PREFIX}/lib")
    endif()
endforeach()
file(COPY "${SOURCE_DIR}/src/include/microhttpd.h" DESTINATION "${PREFIX}/include")
