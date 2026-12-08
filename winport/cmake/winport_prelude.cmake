# Copyright 2026 theo-s | Gramoria
# SPDX-License-Identifier: Apache-2.0
# Injected into every MoonRay project() via CMAKE_PROJECT_INCLUDE_BEFORE (set by scripts/build_moonray.ps1),
# so Windows behaviour lives here instead of in upstream files.
include_guard(GLOBAL)
set(OMR_WINPORT_CMAKE_DIR "${CMAKE_CURRENT_LIST_DIR}")

# Directory links: upstream uses file(CREATE_LINK ... SYMBOLIC), which needs a privilege (or Developer
# Mode) on Windows. Junctions need neither. Upstream call sites are switched to this by a one-line patch.
function(omr_create_dir_link target link)
    if(WIN32)
        get_filename_component(linkDir "${link}" DIRECTORY)
        get_filename_component(resolved "${target}" ABSOLUTE BASE_DIR "${linkDir}")
        file(MAKE_DIRECTORY "${resolved}")
        if(EXISTS "${link}" OR IS_SYMLINK "${link}")
            file(REMOVE "${link}")
            if(IS_DIRECTORY "${link}")
                execute_process(COMMAND cmd /c rmdir "${link}")
            endif()
        endif()
        file(TO_NATIVE_PATH "${link}" nlink)
        file(TO_NATIVE_PATH "${resolved}" ntarget)
        execute_process(COMMAND cmd /c mklink /J "${nlink}" "${ntarget}"
                        RESULT_VARIABLE rc OUTPUT_QUIET ERROR_VARIABLE err)
        if(NOT rc EQUAL 0)
            message(FATAL_ERROR "omr_create_dir_link: junction ${link} -> ${resolved} failed: ${err}")
        endif()
    else()
        file(CREATE_LINK "${target}" "${link}" SYMBOLIC)
    endif()
endfunction()

# Upstream sets ISPC_HEADER_DIRECTORY to "/<dir relative to CMAKE_BINARY_DIR>"; on Windows a leading
# "/" means the drive root. Patch 0003 prefixes it with this root (empty = upstream behaviour).
if(WIN32)
    set(OMR_ISPC_HEADER_ROOT "${CMAKE_BINARY_DIR}")
else()
    set(OMR_ISPC_HEADER_ROOT "")
endif()

if(WIN32)
    # Windows headers: no min/max macros, lean, no CRT deprecation noise; target Windows 10+.
    # _HAS_AUTO_PTR_ETC: keep auto_ptr/random_shuffle/unary_function in MSVC's C++17 STL, as upstream
    # already does for libc++ (_LIBCPP_ENABLE_CXX17_REMOVED_*); OpenVDB's log4cplus path needs auto_ptr.
    # NOGDI everywhere: GDI's ERROR / OPAQUE / TRANSPARENT macros collide with MoonRay enums (mcrt_messages
    # BaseFrame::ERROR...), and any header may be the first to pull <windows.h> (the Arras SDK's
    # UdpSyslog_noboost.h does, via winsock2.h, before the compat layer's clean-up). MoonRay uses no GDI.
    add_compile_definitions(NOGDI NOMINMAX WIN32_LEAN_AND_MEAN _CRT_SECURE_NO_WARNINGS _SCL_SECURE_NO_WARNINGS
                            _USE_MATH_DEFINES _WIN32_WINNT=0x0A00 BOOST_ALL_DYN_LINK BOOST_ALL_NO_LIB
                            _HAS_AUTO_PTR_ETC=1
                            # std::aligned_storage with alignment > alignof(max_align_t), as libstdc++ allows
                            _ENABLE_EXTENDED_ALIGNED_STORAGE)
    # The POSIX compat headers are searched before the CRT and SDK folders: a few (stdio.h, signal.h)
    # extend the CRT's with #include_next, the rest (unistd.h, sched.h, sys/*.h...) do not exist in the CRT.
    # winport_prelude.h (ssize_t, sincos, strcasecmp...) is force-included in C and C++ (not ISPC).
    get_filename_component(_winport_compat "${CMAKE_CURRENT_LIST_DIR}/../compat/include" ABSOLUTE)
    # Not for CUDA: nvcc runs MSVC cl, which has no #include_next (the .cu code needs none of it).
    include_directories(BEFORE "$<$<COMPILE_LANGUAGE:C,CXX,ISPC>:${_winport_compat}>")
    add_compile_options("$<$<COMPILE_LANGUAGE:C,CXX>:/FI${_winport_compat}/winport_prelude.h>")
    # The MSVC ABI mangles class vs struct differently (Itanium does not): a forward declaration
    # with the wrong keyword becomes an unresolved symbol at link time. Warn on every mismatch (not an
    # error: ISPC-generated stubs use `struct X*` members harmlessly).
    add_compile_options("$<$<COMPILE_LANGUAGE:CXX>:-Wmismatched-tags>")
    # Linux .so files export every symbol; Windows DLLs export none. Export all functions/classes
    # (data symbols still need explicit dllimport - handled per case).
    set(CMAKE_WINDOWS_EXPORT_ALL_SYMBOLS ON)
    # Upstream relies on GCC's gnu++17 default on Linux (cxx_std_17 is only requested on macOS in
    # places); clang-cl defaults to C++14, so make C++17 the floor for every target.
    if(NOT DEFINED CMAKE_CXX_STANDARD)
        set(CMAKE_CXX_STANDARD 17)
    endif()
    # GNU-driver clang next to clang-cl (assembles .incbin data files for COFF, see pbr sampler data).
    find_program(OMR_WINPORT_CLANG NAMES clang REQUIRED)
    # No RPATH on Windows: a DLL is found next to the exe (or on PATH). Put every DLL/exe of the
    # build in one folder so build-time tools (rdl2_json_exporter...) and tests run in place.
    if(NOT CMAKE_RUNTIME_OUTPUT_DIRECTORY)
        set(CMAKE_RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin")
    endif()
    # DLLs built only from ISPC objects carry no CRT /DEFAULTLIB directives; give every link the
    # dynamic CRT (the same one /MD selects), so lld-link finds _DllMainCRTStartup and _fltused.
    add_link_options(/DEFAULTLIB:msvcrt.lib /DEFAULTLIB:vcruntime.lib /DEFAULTLIB:ucrt.lib)
    # CMake's /EHsc lets the compiler assume extern "C" functions never throw. A DSO's rdl2_declare /
    # rdl2_create entry points are extern "C" and may throw, as on Linux, for rdl2 to catch.
    add_compile_options($<$<COMPILE_LANGUAGE:CXX>:/EHc->)
    # A std::thread gets the stack reserve of the process's exe: 1 MB unless the exe says otherwise,
    # where Linux gives every thread 8 MB. MoonRay's render threads recurse deeply on scenes with raised
    # ray depths (glass), so every exe reserves Linux's 8 MB.
    add_link_options("$<$<STREQUAL:$<TARGET_PROPERTY:TYPE>,EXECUTABLE>:/STACK:8388608>")
    # Every exe declares UTF-8 as its code page and long paths as allowed, as Houdini's own do: MoonRay
    # passes file names to OpenImageIO, which reads them as UTF-8, through narrow-character APIs.
    function(_omr_add_exe_manifests dir)
        get_property(targets DIRECTORY "${dir}" PROPERTY BUILDSYSTEM_TARGETS)
        foreach(t IN LISTS targets)
            get_target_property(type ${t} TYPE)
            if(type STREQUAL "EXECUTABLE")
                target_sources(${t} PRIVATE "${OMR_WINPORT_CMAKE_DIR}/winport.manifest")
            endif()
        endforeach()
        get_property(subdirs DIRECTORY "${dir}" PROPERTY SUBDIRECTORIES)
        foreach(d IN LISTS subdirs)
            _omr_add_exe_manifests("${d}")
        endforeach()
    endfunction()
    cmake_language(DEFER DIRECTORY "${CMAKE_SOURCE_DIR}" CALL _omr_add_exe_manifests "${CMAKE_SOURCE_DIR}")
    # Upstream's unit tests expect their executable in their own build folder, next to their test DSOs
    # (DSO search path ".") and data files, as on every other platform: they are built there, and
    # ctest puts bin/ first on PATH so they still find the build's DLLs.
    function(_omr_test_layout dir)
        get_property(targets DIRECTORY "${dir}" PROPERTY BUILDSYSTEM_TARGETS)
        get_property(binDir DIRECTORY "${dir}" PROPERTY BINARY_DIR)
        foreach(t IN LISTS targets)
            get_target_property(type ${t} TYPE)
            if(type STREQUAL "EXECUTABLE" AND t MATCHES "_tests$")
                set_target_properties(${t} PROPERTIES RUNTIME_OUTPUT_DIRECTORY "${binDir}")
            endif()
        endforeach()
        get_property(tests DIRECTORY "${dir}" PROPERTY TESTS)
        foreach(t IN LISTS tests)
            set_property(TEST ${t} DIRECTORY "${dir}" APPEND PROPERTY
                ENVIRONMENT_MODIFICATION "PATH=path_list_prepend:${CMAKE_BINARY_DIR}/bin")
        endforeach()
        get_property(subdirs DIRECTORY "${dir}" PROPERTY SUBDIRECTORIES)
        foreach(d IN LISTS subdirs)
            _omr_test_layout("${d}")
        endforeach()
    endfunction()
    # deferred unconditionally: BUILD_TESTING is only defined later, by include(CTest), and without tests
    # there is nothing for it to change
    cmake_language(DEFER DIRECTORY "${CMAKE_SOURCE_DIR}" CALL _omr_test_layout "${CMAKE_SOURCE_DIR}")
    # The MaterialX colour transforms have object paths of up to 223 characters below the build folder.
    # ISPC opens them within the 260-character limit unless Windows long paths are enabled and the ISPC
    # executable declares long-path support (building/Windows adds that declaration).
    string(LENGTH "${CMAKE_BINARY_DIR}" _omr_build_dir_length)
    if(BUILD_MATERIALX_SHADERS AND _omr_build_dir_length GREATER 35)
        cmake_host_system_information(RESULT _omr_long_paths QUERY WINDOWS_REGISTRY
            "HKLM/SYSTEM/CurrentControlSet/Control/FileSystem" VALUE LongPathsEnabled)
        set(_omr_ispc_long_paths "")
        if(CMAKE_ISPC_COMPILER AND EXISTS "${CMAKE_ISPC_COMPILER}")
            file(STRINGS "${CMAKE_ISPC_COMPILER}" _omr_ispc_long_paths REGEX "longPathAware" LIMIT_COUNT 1)
        endif()
        if(NOT (_omr_long_paths EQUAL 1 AND _omr_ispc_long_paths))
            message(FATAL_ERROR "The build folder path is ${_omr_build_dir_length} characters long; with "
                "BUILD_MATERIALX_SHADERS it must be 35 or fewer (for example C:/MoonRay/build), or enable "
                "Windows long paths (LongPathsEnabled) and use the ISPC from building/Windows: ${CMAKE_BINARY_DIR}")
        endif()
    endif()
    # A whole-tree build (CMakeWindowsPresets.json) also installs what the tree needs to run on its own.
    if(OMR_WINPORT_RELEASE)
        include("${CMAKE_CURRENT_LIST_DIR}/winport_release.cmake")
        cmake_language(DEFER DIRECTORY "${CMAKE_SOURCE_DIR}" CALL omr_winport_release_install)
    endif()
    # Upstream links bare "atomic" (GNU libatomic), "pthread" and "dl" libraries. The MSVC runtime has
    # the atomics built in, and winport's pthread.h / dlfcn.h are header-only: empty targets of those
    # names make the links resolve to nothing.
    foreach(_lib atomic pthread dl)
        if(NOT TARGET ${_lib})
            add_library(${_lib} INTERFACE IMPORTED GLOBAL)
        endif()
    endforeach()
endif()
