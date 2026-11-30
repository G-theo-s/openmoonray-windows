# Copyright 2026 theo-s | Gramoria
# SPDX-License-Identifier: Apache-2.0
#
# Windows counterpart of setup.sh: sets up this PowerShell session to use the MoonRay release this script
# sits in (moonray, moonray_gui, denoise, rdl2_* tools, Arras). Dot-source it:
#     . <release>\scripts\setup.ps1
# Nothing is written to the system or user environment.

$omrRoot = Split-Path $PSScriptRoot -Parent
Write-Output "Setting up MoonRay release in $omrRoot"

# Arras needs execComp on PATH; bin\ also holds every dependency DLL, so it goes first
$env:PATH = (Join-Path $omrRoot "bin") + ";" + $env:PATH

# where moonray finds its DSOs (shaders, lights, geometry procedurals...)
$env:RDL2_DSO_PATH = Join-Path $omrRoot "rdl2dso"

# where XPU mode finds its GPU programs: <REZ_MOONRAY_ROOT>\shaders
$env:REZ_MOONRAY_ROOT = $omrRoot

# Arras session definitions, when this release has them
$sessions = Join-Path $omrRoot "sessions"
if (Test-Path $sessions) { $env:ARRAS_SESSION_PATH = $sessions }

# shader descriptions for the Hydra / Sdr plugins (written once, like setup.sh does)
$classes = Join-Path $omrRoot "shader_json"
if (-not (Test-Path $classes)) {
    $coredata = Join-Path $omrRoot "coredata"
    if (Test-Path $coredata) {
        $classes = $coredata
    } else {
        Write-Output "Building shader descriptions..."
        & (Join-Path $omrRoot "bin\rdl2_json_exporter.exe") --out "$classes\" --sparse | Out-Null
        Write-Output "...done"
    }
}
$env:MOONRAY_CLASS_PATH = $classes

# Hydra plugins, when this release has them
$pxr = Join-Path $omrRoot "plugin\pxr"
if (Test-Path $pxr) {
    $env:PXR_PLUGINPATH_NAME = (@($pxr) + @($env:PXR_PLUGINPATH_NAME | Where-Object { $_ })) -join ";"
}
