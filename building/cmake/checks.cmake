# Host checks. Fail at configure time, with a message that says how to fix it,
# instead of failing hours into a build. Included after the profile is loaded.

if(APPLE)
    # B004: see building/MAINTAINERS.md#b004 (supported macOS host and GPU backend).
    if(NOT CMAKE_HOST_SYSTEM_PROCESSOR STREQUAL "arm64")
        message(
            FATAL_ERROR "Apple silicon (arm64) is required; found ${CMAKE_HOST_SYSTEM_PROCESSOR}"
        )
    endif()
    if(MOONRAY_USE_OPTIX)
        message(FATAL_ERROR "XPU (OptiX) is Linux only; macOS renders on the GPU with Metal")
    endif()

    # Direct Xcode compiler paths need an explicit SDK, unlike /usr/bin's shims.
    if(NOT IS_ABSOLUTE "${CMAKE_OSX_SYSROOT}")
        set(_moonray_sdk "${CMAKE_OSX_SYSROOT}")
        if(NOT _moonray_sdk)
            set(_moonray_sdk macosx)
        endif()
        # Preserve xcrun's versioned SDK bundle path rather than resolving its symlink.
        execute_process(
            COMMAND xcrun --sdk "${_moonray_sdk}" --show-sdk-path OUTPUT_VARIABLE CMAKE_OSX_SYSROOT
            OUTPUT_STRIP_TRAILING_WHITESPACE COMMAND_ERROR_IS_FATAL ANY
        )
    endif()
    if(NOT IS_DIRECTORY "${CMAKE_OSX_SYSROOT}/usr/include")
        message(
            FATAL_ERROR
                "macOS SDK headers not found in '${CMAKE_OSX_SYSROOT}'. "
                "Select a complete Xcode installation or set CMAKE_OSX_SYSROOT to a macOS SDK."
        )
    endif()

elseif(WIN32)
    # B041: see building/MAINTAINERS.md#b041 (MSVC for dependencies, clang-cl for MoonRay).
    if(NOT MSVC OR CMAKE_CXX_COMPILER_ID STREQUAL "Clang")
        message(
            FATAL_ERROR
                "The dependencies build with MSVC (cl); found ${CMAKE_CXX_COMPILER_ID}.\n"
                "Configure from an \"x64 Native Tools Command Prompt for VS 2022\" with CC and CXX unset."
        )
    endif()
    if(NOT CMAKE_SIZEOF_VOID_P EQUAL 8)
        message(FATAL_ERROR "A 64-bit (x64) MSVC environment is required")
    endif()
    if(MSVC_TOOLSET_VERSION LESS 143)
        message(FATAL_ERROR "Visual Studio 2022 (MSVC toolset v143) or newer is required")
    endif()
    find_program(MOONRAY_CLANG_CL clang-cl)
    if(NOT MOONRAY_CLANG_CL)
        message(
            FATAL_ERROR
                "clang-cl (LLVM 17 or newer) is required to build MoonRay and was not found on PATH.\n"
                "Install the Visual Studio component \"C++ Clang tools for Windows\", or LLVM, "
                "or pass -DMOONRAY_CLANG_CL=<path to clang-cl.exe>"
        )
    endif()
    if(MOONRAY_USE_OPTIX)
        # B054: see building/MAINTAINERS.md#b054 (XPU on Windows).
        if(NOT EXISTS "${CUDAToolkit_ROOT}/bin/nvcc.exe")
            message(
                FATAL_ERROR
                    "XPU needs the CUDA toolkit, but '${CUDAToolkit_ROOT}/bin/nvcc.exe' was not found.\n"
                    "Install CUDA 12 from NVIDIA (it sets CUDA_PATH) or pass -DCUDAToolkit_ROOT=<dir>"
            )
        endif()
        if(NOT OPTIX_ROOT OR NOT EXISTS "${OPTIX_ROOT}/include/optix.h")
            message(
                FATAL_ERROR
                    "XPU needs the OptiX SDK headers, but OPTIX_ROOT='${OPTIX_ROOT}' has no include/optix.h.\n"
                    "Install OptiX 7.6 from NVIDIA and pass -DOPTIX_ROOT=<SDK dir>"
            )
        endif()
    endif()

    # B041: the profile copies an existing CPython of the profile's major.minor version.
    string(REGEX MATCH "^[0-9]+\\.[0-9]+" _moonray_python_mm ${PYTHON_VERSION})
    if(NOT MOONRAY_WINDOWS_PYTHON)
        execute_process(
            COMMAND py -${_moonray_python_mm} -c "import sys; print(sys.base_prefix)"
            OUTPUT_VARIABLE _moonray_python_root OUTPUT_STRIP_TRAILING_WHITESPACE ERROR_QUIET
            RESULT_VARIABLE _moonray_python_result
        )
        if(_moonray_python_result EQUAL 0 AND _moonray_python_root)
            file(TO_CMAKE_PATH "${_moonray_python_root}" _moonray_python_root)
            set(MOONRAY_WINDOWS_PYTHON "${_moonray_python_root}" CACHE PATH "" FORCE)
        endif()
    endif()
    string(REPLACE "." "" _moonray_python_nodot ${_moonray_python_mm})
    foreach(file python.exe include/Python.h libs/python${_moonray_python_nodot}.lib)
        if(NOT EXISTS "${MOONRAY_WINDOWS_PYTHON}/${file}")
            message(
                FATAL_ERROR
                    "Python ${_moonray_python_mm} with its headers and libraries is required, but "
                    "'${MOONRAY_WINDOWS_PYTHON}' has no ${file}.\n"
                    "Install Python ${_moonray_python_mm} from python.org (the default options include "
                    "the py launcher), or pass -DMOONRAY_WINDOWS_PYTHON=<installation directory>"
            )
        endif()
    endforeach()
    execute_process(
        COMMAND "${MOONRAY_WINDOWS_PYTHON}/python.exe" -c
                "import sys; print('%d.%d' % sys.version_info[:2])"
        OUTPUT_VARIABLE _moonray_python_found OUTPUT_STRIP_TRAILING_WHITESPACE
    )
    if(NOT _moonray_python_found STREQUAL _moonray_python_mm)
        message(
            FATAL_ERROR
                "'${MOONRAY_WINDOWS_PYTHON}' is Python ${_moonray_python_found}; "
                "the profile needs ${_moonray_python_mm}"
        )
    endif()

elseif(UNIX)
    # B033: see building/MAINTAINERS.md#b033 (profile compiler minimum).
    # The compiler must be GCC at least as new as the profile asks for.
    if(NOT CMAKE_CXX_COMPILER_ID STREQUAL "GNU" OR CMAKE_CXX_COMPILER_VERSION VERSION_LESS
                                                   ${MOONRAY_MIN_GCC}
    )
        message(
            FATAL_ERROR
                "GCC >= ${MOONRAY_MIN_GCC} is required; found ${CMAKE_CXX_COMPILER_ID} ${CMAKE_CXX_COMPILER_VERSION}.\n"
                "On Rocky 9: sudo dnf install gcc-toolset-${MOONRAY_MIN_GCC}-gcc-c++ && "
                "source /opt/rh/gcc-toolset-${MOONRAY_MIN_GCC}/enable"
        )
    endif()

    # The old system TBB headers make OpenUSD pick the wrong TBB API.
    # B005: see building/MAINTAINERS.md#b005.
    if(EXISTS /usr/include/tbb/tbb_stddef.h)
        message(
            FATAL_ERROR "Legacy system TBB headers found (/usr/include/tbb/tbb_stddef.h).\n"
                        "Remove them first: sudo dnf remove tbb-devel"
        )
    endif()

    if(MOONRAY_USE_OPTIX)
        # B008: see building/MAINTAINERS.md#b008 (fail early for missing external SDKs).
        if(NOT EXISTS "${CUDAToolkit_ROOT}/bin/nvcc")
            string(REPLACE . - _cuda_package ${MOONRAY_CUDA_VERSION})
            message(
                FATAL_ERROR
                    "XPU needs CUDA ${MOONRAY_CUDA_VERSION}, but '${CUDAToolkit_ROOT}/bin/nvcc' was not found.\n"
                    "Install it (sudo dnf install cuda-toolkit-${_cuda_package}) or pass -DCUDAToolkit_ROOT=<dir>"
            )
        endif()
        if(NOT OPTIX_ROOT OR NOT EXISTS "${OPTIX_ROOT}/include/optix.h")
            message(
                FATAL_ERROR
                    "XPU needs the OptiX SDK headers, but OPTIX_ROOT='${OPTIX_ROOT}' has no include/optix.h.\n"
                    "Download OptiX 7.6 from NVIDIA and pass -DOPTIX_ROOT=<SDK dir>"
            )
        endif()
    endif()

else()
    message(FATAL_ERROR "Unsupported host OS: ${CMAKE_HOST_SYSTEM_NAME}")
endif()
