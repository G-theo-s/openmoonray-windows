# B001: see building/MAINTAINERS.md#b001 (separate ISPC).
# B034: see building/MAINTAINERS.md#b034 (denoiser device selection).
# Uses the newer ISPC (tools/ispc-oidn). On Linux the CUDA device is built only for XPU;
# the SYCL and HIP devices are never built. Windows XPU denoises with OptiX (B054).

if(NOT APPLE)
    set(_oidn_devices -DOIDN_DEVICE_SYCL=OFF -DOIDN_DEVICE_HIP=OFF)
    if(MOONRAY_USE_OPTIX AND NOT WIN32)
        list(
            APPEND _oidn_devices -DOIDN_DEVICE_CUDA=ON -DCUDAToolkit_ROOT=${CUDAToolkit_ROOT}
            -DCMAKE_CUDA_COMPILER=${CUDAToolkit_ROOT}/bin/nvcc
        )
    else()
        list(APPEND _oidn_devices -DOIDN_DEVICE_CUDA=OFF)
    endif()
endif()

set(_oidn_submodules "")
if(WIN32)
    # B047: see building/MAINTAINERS.md#b047. The CUDA and HIP devices are never built on
    # Windows, and their submodules hold paths too long for a default Git checkout.
    set(_oidn_submodules GIT_SUBMODULES weights external/mkl-dnn)
endif()

moonray_cmake_dep(
    oidn
    GIT_REPOSITORY https://github.com/RenderKit/oidn.git
    GIT_TAG v${OIDN_VERSION}
    ${_oidn_submodules}
    DEPENDS onetbb ispc-oidn
    CMAKE_ARGS -DOIDN_APPS=OFF -DTBB_ROOT=${MOONRAY_TBB_ROOT}
               -DISPC_EXECUTABLE=${MOONRAY_ISPC_OIDN} ${_oidn_devices}
    ARTIFACTS lib/libOpenImageDenoise.*
)
