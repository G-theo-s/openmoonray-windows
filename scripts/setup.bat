@echo off
rem Copyright 2026 theo-s | Gramoria
rem SPDX-License-Identifier: Apache-2.0
rem
rem Windows counterpart of setup.sh for cmd.exe: sets up THIS command prompt to use the MoonRay release this
rem script sits in (moonray, moonray_gui, denoise, rdl2_* tools, Arras). Run it with:  call <release>\scripts\setup.bat
rem Nothing is written to the system or user environment.

for %%I in ("%~dp0..") do set "OMR_ROOT=%%~fI"
echo Setting up MoonRay release in %OMR_ROOT%

rem Arras needs execComp on PATH; bin\ also holds every dependency DLL, so it goes first
set "PATH=%OMR_ROOT%\bin;%PATH%"

rem where moonray finds its DSOs (shaders, lights, geometry procedurals...)
set "RDL2_DSO_PATH=%OMR_ROOT%\rdl2dso"

rem where XPU mode finds its GPU programs: <REZ_MOONRAY_ROOT>\shaders
set "REZ_MOONRAY_ROOT=%OMR_ROOT%"

rem Arras session definitions, when this release has them
if exist "%OMR_ROOT%\sessions" set "ARRAS_SESSION_PATH=%OMR_ROOT%\sessions"

rem shader descriptions for the Hydra / Sdr plugins (written once, like setup.sh does)
set "MOONRAY_CLASS_PATH=%OMR_ROOT%\shader_json"
if not exist "%OMR_ROOT%\shader_json" (
    if exist "%OMR_ROOT%\coredata" (
        set "MOONRAY_CLASS_PATH=%OMR_ROOT%\coredata"
    ) else (
        echo Building shader descriptions...
        "%OMR_ROOT%\bin\rdl2_json_exporter.exe" --out "%OMR_ROOT%\shader_json\" --sparse >nul
        echo ...done
    )
)

rem Hydra plugins, when this release has them
if exist "%OMR_ROOT%\plugin\pxr" set "PXR_PLUGINPATH_NAME=%OMR_ROOT%\plugin\pxr;%PXR_PLUGINPATH_NAME%"
