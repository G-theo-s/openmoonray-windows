# Copyright 2026 theo-s | Gramoria
# SPDX-License-Identifier: Apache-2.0
# Install rules that make the installed tree run on its own on Windows, where there is no RPATH: the
# dependency and runtime DLLs next to the executables, USD's plugin registry, the bundled Python for the
# Python tools. Called once, at the end of the top-level configure, when OMR_WINPORT_RELEASE is ON.

function(omr_winport_release_install)
    if(NOT OMR_DEPS_ROOT)
        message(FATAL_ERROR "OMR_WINPORT_RELEASE needs OMR_DEPS_ROOT (the dependency install)")
    endif()

    # Dependency DLLs: Windows looks next to the executable first, so a render started from a DCC whose
    # PATH lists its own TBB or OpenImageIO still loads these.
    file(GLOB depDlls "${OMR_DEPS_ROOT}/bin/*.dll" "${OMR_DEPS_ROOT}/lib/*.dll")
    install(FILES ${depDlls} DESTINATION bin)

    # USD finds its plugins next to its DLLs (<dll dir>/usd/*/resources/plugInfo.json).
    if(IS_DIRECTORY "${OMR_DEPS_ROOT}/lib/usd")
        install(DIRECTORY "${OMR_DEPS_ROOT}/lib/usd" DESTINATION bin)
    endif()

    # The CUDA runtime for XPU and OptiX; it loads the driver lazily, so machines without an NVIDIA GPU
    # still run.
    if(CMAKE_CUDA_COMPILER)
        get_filename_component(cudaBin "${CMAKE_CUDA_COMPILER}" DIRECTORY)
        file(GLOB cudart "${cudaBin}/cudart64_*.dll")
        install(FILES ${cudart} DESTINATION bin)
    endif()

    # Qt for arras_render: the modules it links and the Windows platform and style plugins.
    if((BUILD_QT_APPS OR BUILD_ARRAS_RENDER) AND Qt5_DIR)
        get_filename_component(qtRoot "${Qt5_DIR}/../../.." ABSOLUTE)
        foreach(module Core Gui Widgets Script)
            install(FILES "${qtRoot}/bin/Qt5${module}.dll" DESTINATION bin)
        endforeach()
        install(FILES "${qtRoot}/plugins/platforms/qwindows.dll" DESTINATION bin/platforms)
        install(FILES "${qtRoot}/plugins/styles/qwindowsvistastyle.dll" DESTINATION bin/styles)
    endif()

    # The Python tools run on a bundled Python (the python.org embeddable package, plus tkinter from the
    # full Python of the build), through a .cmd launcher each.
    if(OMR_PYTHON_EMBED_ZIP)
        # render_profile_viewer's version module, which upstream's package build generates
        set(rpvVersion "")
        set(rpvCfg "${CMAKE_SOURCE_DIR}/moonray/render_profile_viewer/setup.cfg")
        if(EXISTS "${rpvCfg}")
            file(STRINGS "${rpvCfg}" rpvLine REGEX "^version *=")
            string(REGEX REPLACE "^version *= *" "" rpvVersion "${rpvLine}")
        endif()
        file(TO_CMAKE_PATH "${OMR_PYTHON_EMBED_ZIP}" embedZip)
        file(TO_CMAKE_PATH "${Python_ROOT_DIR}" pythonRoot)
        install(CODE "
            set(OMR_PYTHON_EMBED_ZIP \"${embedZip}\")
            set(OMR_PYTHON_ROOT \"${pythonRoot}\")
            set(OMR_RPV_VERSION \"${rpvVersion}\")
        ")
        install(SCRIPT "${OMR_WINPORT_CMAKE_DIR}/winport_install_python.cmake")
    endif()
endfunction()
