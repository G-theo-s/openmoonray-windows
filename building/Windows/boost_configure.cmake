# Copyright 2026 theo-s | Gramoria
# SPDX-License-Identifier: Apache-2.0
# Boost's configure step (cmake -P): builds b2 and writes project-config.jam for MSVC and Python.
# Expects SOURCE_DIR and PYTHON_ROOT, and the Visual Studio environment (VCINSTALLDIR, VCToolsInstallDir).

# bootstrap.bat finds the compiler with vswhere, which the Visual Studio prompt does not put on PATH, and
# calls its helper scripts from the current folder
set(pf86 "ProgramFiles(x86)")
set(vswhereDir "$ENV{${pf86}}/Microsoft Visual Studio/Installer")
execute_process(COMMAND ${CMAKE_COMMAND} -E env --unset=NoDefaultCurrentDirectoryInExePath
        "PATH=${vswhereDir};$ENV{PATH}" cmd /c "${SOURCE_DIR}/bootstrap.bat" vc143
    WORKING_DIRECTORY "${SOURCE_DIR}" RESULT_VARIABLE rc)
if(NOT rc EQUAL 0)
    message(FATAL_ERROR "Boost bootstrap failed (${rc})")
endif()

file(TO_CMAKE_PATH "$ENV{VCToolsInstallDir}/bin/Hostx64/x64/cl.exe" cl)
file(TO_CMAKE_PATH "$ENV{VCINSTALLDIR}/Auxiliary/Build/vcvarsall.bat" vcvarsall)
file(WRITE "${SOURCE_DIR}/project-config.jam"
    "using msvc : 14.3 : \"${cl}\" : <setup>\"${vcvarsall}\" ;\n"
    "using python : 3.13 : \"${PYTHON_ROOT}/python.exe\" : \"${PYTHON_ROOT}/include\" : \"${PYTHON_ROOT}/libs\" ;\n")
