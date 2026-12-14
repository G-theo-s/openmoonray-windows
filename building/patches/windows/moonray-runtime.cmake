# B052: see building/MAINTAINERS.md#b052.
# Copies the dependency DLLs and USD's plugin resources next to MoonRay's executables.
# Windows has no RPATH; it loads DLLs from the executable's directory first, so a MoonRay
# process started from a DCC whose PATH lists other builds of TBB, OIIO or USD still loads
# the libraries MoonRay was built against.

file(GLOB _dlls "${PREFIX}/bin/*.dll" "${PREFIX}/lib/*.dll")
if(NOT _dlls)
    message(FATAL_ERROR "No DLLs in ${PREFIX}/bin or ${PREFIX}/lib")
endif()
file(COPY ${_dlls} DESTINATION "${DESTINATION}")
# B054: XPU builds also carry the CUDA runtime, which loads the NVIDIA driver only when used.
if(CUDA_BIN)
    file(GLOB _cudart "${CUDA_BIN}/cudart64_*.dll")
    if(NOT _cudart)
        message(FATAL_ERROR "No cudart64_*.dll in ${CUDA_BIN}")
    endif()
    file(COPY ${_cudart} DESTINATION "${DESTINATION}")
endif()
# USD finds its plugins in a usd directory beside its own DLLs.
if(EXISTS "${PREFIX}/lib/usd")
    file(COPY "${PREFIX}/lib/usd" DESTINATION "${DESTINATION}")
endif()
