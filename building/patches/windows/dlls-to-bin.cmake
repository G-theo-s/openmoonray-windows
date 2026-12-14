# B049: see building/MAINTAINERS.md#b049.
# Copies the DLLs matching PATTERN that a dependency installs into PREFIX/lib to PREFIX/bin,
# where Windows finds them at run time. Its CMake package files keep pointing at lib.

file(GLOB _dlls "${PREFIX}/lib/${PATTERN}")
if(NOT _dlls)
    message(FATAL_ERROR "No ${PATTERN} in ${PREFIX}/lib")
endif()
file(COPY ${_dlls} DESTINATION "${PREFIX}/bin")
