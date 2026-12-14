# Copyright 2026 theo-s | Gramoria
# SPDX-License-Identifier: Apache-2.0
# Install step (install(SCRIPT)): the bundled Python runtime and the launchers of the Python tools.
# Expects OMR_PYTHON_EMBED_ZIP and OMR_PYTHON_ROOT.

set(prefix "$ENV{DESTDIR}${CMAKE_INSTALL_PREFIX}")
set(runtime "${prefix}/python/runtime")

if(NOT EXISTS "${runtime}/python.exe")
    file(ARCHIVE_EXTRACT INPUT "${OMR_PYTHON_EMBED_ZIP}" DESTINATION "${runtime}")
endif()

# tkinter (rdla_gui), which the embeddable package leaves out
if(EXISTS "${OMR_PYTHON_ROOT}/DLLs/_tkinter.pyd")
    file(COPY "${OMR_PYTHON_ROOT}/DLLs/_tkinter.pyd" "${OMR_PYTHON_ROOT}/DLLs/tcl86t.dll"
              "${OMR_PYTHON_ROOT}/DLLs/tk86t.dll" DESTINATION "${runtime}")
    file(COPY "${OMR_PYTHON_ROOT}/Lib/tkinter" DESTINATION "${runtime}/Lib"
         PATTERN "__pycache__" EXCLUDE PATTERN "test" EXCLUDE)
    foreach(tcl tcl8 tcl8.6 tk8.6)
        file(COPY "${OMR_PYTHON_ROOT}/tcl/${tcl}" DESTINATION "${runtime}/tcl" PATTERN "demos" EXCLUDE)
    endforeach()
endif()

# the embeddable runtime ignores PYTHONPATH: its ._pth file is the whole search path
file(GLOB pth "${runtime}/python*._pth")
get_filename_component(pthName "${pth}" NAME)
string(REGEX REPLACE "\\._pth$" ".zip" zipName "${pthName}")
file(WRITE "${pth}" "${zipName}\n.\nLib\n..\\lib\\python3.13\n")

# import libraries are not needed at run time
file(GLOB importLibs "${prefix}/python/lib/python3.13/scene_rdl2/*.lib")
if(importLibs)
    file(REMOVE ${importLibs})
endif()

# a .cmd launcher per Python tool (Windows does not run shebang scripts)
file(GLOB tools LIST_DIRECTORIES false "${prefix}/bin/*")
foreach(tool IN LISTS tools)
    get_filename_component(ext "${tool}" EXT)
    if(ext)
        continue()
    endif()
    file(STRINGS "${tool}" first LIMIT_COUNT 1)
    if(NOT first MATCHES "^#!.*python")
        continue()
    endif()
    get_filename_component(name "${tool}" NAME)
    file(WRITE "${tool}.cmd"
        "@echo off\r\n"
        "if not defined RDL2_DSO_PATH set \"RDL2_DSO_PATH=%~dp0..\\rdl2dso\"\r\n"
        "\"%~dp0..\\python\\runtime\\python.exe\" \"%~dp0${name}\" %*\r\n")
endforeach()

# render_profile_viewer needs PySide6 with its charts, numpy and OpenImageIO, so it runs on the user's Python.
# It gets a folder of its own: python/lib also holds modules built for the bundled Python.
set(rpvInstalled "${prefix}/python/lib/python3.13/render_profile_viewer")
set(rpv "${prefix}/python/render_profile_viewer")
if(EXISTS "${rpvInstalled}/mainwindow.py")
    file(COPY "${rpvInstalled}" DESTINATION "${rpv}")
    file(REMOVE_RECURSE "${rpvInstalled}")
    if(OMR_RPV_VERSION)
        file(WRITE "${rpv}/render_profile_viewer/_version.py" "__version__ = \"${OMR_RPV_VERSION}\"\n")
    endif()
    file(WRITE "${prefix}/bin/render_profile_viewer.cmd"
        "@echo off\r\n"
        "rem needs Python 3 with PySide6, numpy and OpenImageIO:\r\n"
        "rem   python -m pip install PySide6 numpy OpenImageIO\r\n"
        "set \"PYTHONPATH=%~dp0..\\python\\render_profile_viewer;%PYTHONPATH%\"\r\n"
        "where py >nul 2>nul\r\n"
        "if %errorlevel%==0 (py -3 -m render_profile_viewer.mainwindow %*) else (python -m render_profile_viewer.mainwindow %*)\r\n")
endif()
