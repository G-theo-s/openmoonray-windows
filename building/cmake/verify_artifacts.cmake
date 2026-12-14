# Usage: cmake -DPREFIX=<dir> -DNAME=<recipe> -DARTIFACTS="glob;glob" -P verify_artifacts.cmake
# B011: see building/MAINTAINERS.md#b011 (install success must include expected files).
# B042: see building/MAINTAINERS.md#b042 (Windows file names).

foreach(pattern IN LISTS ARTIFACTS)
    file(GLOB found "${PREFIX}/${pattern}")
    if(NOT found AND CMAKE_HOST_WIN32)
        # Patterns use Unix names (lib/libfoo.*, bin/foo); also accept the Windows names:
        # foo.lib, foo12.lib, libfoo_imp.lib, foo.exe.
        get_filename_component(_dir "${pattern}" DIRECTORY)
        get_filename_component(_file "${pattern}" NAME)
        set(_candidates "")
        if(_dir MATCHES "(^|/)bin$" AND NOT _file MATCHES "\\.")
            list(APPEND _candidates "${_dir}/${_file}.exe")
        endif()
        string(REGEX REPLACE "\\.(\\*|a)$" "*" _stem "${_file}")
        list(APPEND _candidates "${_dir}/${_stem}")
        if(_stem MATCHES "^lib.")
            string(SUBSTRING "${_stem}" 3 -1 _bare)
            list(APPEND _candidates "${_dir}/${_bare}")
        endif()
        foreach(_candidate IN LISTS _candidates)
            file(GLOB found "${PREFIX}/${_candidate}")
            if(found)
                break()
            endif()
        endforeach()
    endif()
    if(NOT found)
        message(
            FATAL_ERROR
                "Recipe '${NAME}' installed successfully but expected artifact is missing: ${PREFIX}/${pattern}"
        )
    endif()
endforeach()
message(STATUS "Recipe '${NAME}': all expected artifacts present")
