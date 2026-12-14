# Copyright 2026 theo-s | Gramoria
# SPDX-License-Identifier: Apache-2.0
<#
.SYNOPSIS
  Builds the Windows installer from an installed MoonRay core (winport/core), its Houdini packages
  (winport/houdini) and, optionally, MoonRay Tools: lays the files out as they install, checks them, then compiles
  moonray.iss with Inno Setup 6.3+.
.EXAMPLE
  winport\installer\stage.ps1 -Core C:\moonray-work\install\core
  # Houdini packages are read from C:\moonray-work\install\houdini-<version>; the installer is written to
  # C:\moonray-work\installer
.EXAMPLE
  winport\installer\stage.ps1 -Core C:\moonray-work\install\core -Tools C:\moonray-work\tools -Standalone C:\moonray-work\install\standalone
  # -Tools: the MoonRay Tools packages, installed with pip install --no-deps --target (see its README);
  # -Standalone: the standalone Hydra layer (winport/standalone) that MoonRay Lookdev runs on
.EXAMPLE
  winport\installer\stage.ps1 -Core C:\moonray-work\install\core -LicenseSources C:\moonray-work\src\windows-vfx2026-xpu
  # -LicenseSources: where the dependency sources were unpacked (the superbuild: <work root>\src\<profile>; the
  # standalone layer: <build>\<name>-prefix\src), so each one's license text goes in the install's licenses folder
#>
param(
    [Parameter(Mandatory = $true)][string]$Core,
    [string]$HoudiniPattern = "",   # folder of each Houdini package, {0} = version; default <Core>\..\houdini-{0}
    [string]$Tools = "",            # MoonRay Tools packages; no tools components when empty
    [string]$Standalone = "",       # standalone Hydra layer; no MoonRay Lookdev component when empty
    [string[]]$LicenseSources = @(), # folders holding one source folder per dependency, for their license texts
    [string]$Out = "",              # default <Core>\..\..\installer
    [string]$Iscc = "",             # Inno Setup compiler; found from the registry when empty
    [switch]$NoCompile
)
$ErrorActionPreference = "Stop"
$winport = Split-Path $PSScriptRoot -Parent
$source = Split-Path $winport -Parent
$Core = (Resolve-Path $Core).Path
if (-not (Test-Path "$Core\bin\moonray.exe")) { throw "$Core is not an installed MoonRay (no bin\moonray.exe)" }
if (-not $HoudiniPattern) { $HoudiniPattern = Join-Path (Split-Path $Core -Parent) "houdini-{0}" }
if (-not $Out) { $Out = Join-Path (Split-Path (Split-Path $Core -Parent) -Parent) "installer" }
$supported = Get-Content "$winport\supported.json" -Raw | ConvertFrom-Json
$stage = Join-Path $Out "stage"
$app = Join-Path $stage "app"

function Copy-Tree([string]$from, [string]$to, [string[]]$exclude = @()) {
    & robocopy.exe $from $to /E /NFL /NDL /NJH /NJS /NP @exclude /XD CMakeFiles | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "copying $from to $to failed (robocopy $LASTEXITCODE)" }
    $global:LASTEXITCODE = 0   # 1 to 7 mean files were copied
}

if (Test-Path $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
New-Item -ItemType Directory -Force $app | Out-Null
Write-Host "core: $Core"
Copy-Tree $Core $app @("/XD", "$Core\scripts\Rocky9", "$Core\scripts\macOS", "__pycache__", "/XF", "setup.sh", "*.pyc", "breakpadProcess*")   # no Linux and macOS tools
# the CMake package files give the build's own log4cplus folder; its headers are not part of an install
foreach ($targets in Get-ChildItem "$app\lib\cmake" -Recurse -Filter "*Targets.cmake") {
    $text = [IO.File]::ReadAllText($targets.FullName)
    $portable = [regex]::Replace($text, '(?<=["; ])[A-Za-z]:/[^;"]*;', '')
    if ($portable -ne $text) { [IO.File]::WriteAllText($targets.FullName, $portable) }
}
Copy-Item "$source\LICENSE" "$app\LICENSE"
Copy-Item "$source\THIRD-PARTY.md" "$app\THIRD-PARTY.md"
Copy-Item "$winport\THIRD-PARTY.md" "$app\THIRD-PARTY-WINDOWS.md"

# Houdini packages: the installer fills in the two install paths of moonray.json, and the Houdini whose
# hython runs usd_mipmap_images
$components = @(); $files = @(); $stale = @(); $versions = @()
foreach ($h in $supported.houdini) {
    $from = $HoudiniPattern -f $h.version
    if (-not (Test-Path "$from\moonray.json")) { Write-Warning "no Houdini $($h.version) package in ${from}: left out"; continue }
    Write-Host "Houdini $($h.version): $from"
    $to = Join-Path $app "houdini\$($h.version)"
    Copy-Tree $from $to

    $json = [IO.File]::ReadAllText("$to\moonray.json")
    $template = [regex]::Replace($json, '("MOONRAY_ROOT"\s*:\s*")[^"]*(")', '${1}@MOONRAY_ROOT@${2}')
    $template = [regex]::Replace($template, '("MOONRAY_HOUDINI"\s*:\s*")[^"]*(")', '${1}@MOONRAY_HOUDINI@${2}')
    if ($template -notmatch '@MOONRAY_ROOT@' -or $template -notmatch '@MOONRAY_HOUDINI@') { throw "$from\moonray.json: install paths not found" }
    [IO.File]::WriteAllText("$to\moonray.json.in", $template)
    Remove-Item "$to\moonray.json"

    [IO.File]::WriteAllText("$to\bin\usd_mipmap_images.cmd", (@(
        "@echo off"
        "rem usd_mipmap_images: converts the images a USD file uses to tiled, mip-mapped .tx and rewrites"
        "rem the USD files to use them. See usd_mipmap_images --help."
        "setlocal"
        "set `"PATH=%~dp0;%~dp0..\..\..\bin;%PATH%`""
        "if defined HFS (set `"HYTHON=%HFS%\bin\hython.exe`") else (set `"HYTHON=@HYTHON@`")"
        "`"%HYTHON%`" `"%~dp0usd_mipmap_images.py`" %*"
    ) -join "`r`n") + "`r`n")

    $id = "v" + $h.version.Replace(".", "_")
    $components += "Name: `"houdini\$id`"; Description: `"Houdini $($h.version) ($($h.min_build) or later)`"; Types: full"
    $files += "Source: `"$to\*`"; DestDir: `"{app}\houdini\$($h.version)`"; Components: houdini\$id; Check: HoudiniFound('$($h.version)'); Flags: ignoreversion recursesubdirs createallsubdirs"
    $stale += "Type: filesandordirs; Name: `"{app}\houdini\$($h.version)`"; Check: IsUpgrade"
    $versions += "$($h.version)=$($h.min_build)"
}

# MoonRay Tools, laid out from the install folder like app: MoonRay Render (its package and PySide6, which
# MoonRay Lookdev uses too) and MoonRay Lookdev (QuiltiX, its packages and the standalone Hydra layer). The
# packages go in python\lib\python3.13, which the bundled Python always searches.
$render = Join-Path $stage "render"
$lookdev = Join-Path $stage "lookdev"
$roots = @($app)
$toolComponents = @()
function Write-Launcher([string]$path, [string]$module) {
    New-Item -ItemType Directory -Force (Split-Path $path) | Out-Null
    [IO.File]::WriteAllText($path, (@(
        "@echo off"
        "if not defined RDL2_DSO_PATH set `"RDL2_DSO_PATH=%~dp0..\rdl2dso`""
        "start `"`" `"%~dp0..\python\runtime\pythonw.exe`" -m $module %*"
    ) -join "`r`n") + "`r`n")
}
if ($Tools) {
    $Tools = (Resolve-Path $Tools).Path
    if (-not (Test-Path "$Tools\moonray_render\__main__.py")) { throw "$Tools does not hold the moonray_render package" }
    $skip = @("/XD", "__pycache__", "/XF", "*.pyc", "direct_url.json", "RECORD", "INSTALLER", "REQUESTED")
    $renderItems = '^(moonray_render|PySide6|shiboken6)$|^(moonray_tools|PySide6_Essentials|shiboken6)-.*\.dist-info$'
    $packages = Get-ChildItem $Tools -Directory | Where-Object { $_.Name -ne "bin" }
    foreach ($p in $packages) {
        $to = if ($p.Name -match $renderItems) { $render } else { $lookdev }
        Copy-Tree $p.FullName (Join-Path $to "python\lib\python3.13\$($p.Name)") $skip
    }
    # of Qt, what the tools load: the package also has Qt's developer tools and modules under the GPL alone
    $qt = "$render\python\lib\python3.13\PySide6"
    $qtModules = "Core|Gui|OpenGL|OpenGLWidgets|PrintSupport|Svg|SvgWidgets|UiTools|Widgets|Xml"
    Get-ChildItem $qt | Where-Object { $_.Name -notmatch "^(Qt6?($qtModules)\.(dll|pyd)|pyside6\.abi3\.dll|(msvcp|vcruntime)140.*\.dll|_.*\.py|plugins|support)$" } |
        Remove-Item -Recurse -Force
    Get-ChildItem "$qt\plugins" | Where-Object { $_.Name -notmatch '^(iconengines|imageformats|platforms|styles)$' } | Remove-Item -Recurse -Force
    Remove-Item "$qt\plugins\imageformats\qpdf.dll" -ErrorAction SilentlyContinue
    Write-Launcher "$render\bin\moonray_render.cmd" "moonray_render"
    $roots += $render
    $toolComponents += "render"
    Write-Host "MoonRay Render: $Tools"
    if ($Standalone -and (Test-Path "$Tools\moonray_lookdev\__main__.py") -and (Test-Path "$Tools\QuiltiX")) {
        $Standalone = (Resolve-Path $Standalone).Path
        if (-not (Test-Path "$Standalone\lib\python\pxr\Usdviewq")) { throw "$Standalone is not the standalone Hydra layer" }
        # PySide6 comes with MoonRay Render; headers, CMake files and the layer's own scripts are for building
        Copy-Tree $Standalone "$lookdev\standalone" @("/XD", "__pycache__", "$Standalone\include", "$Standalone\cmake",
            "$Standalone\share", "$Standalone\python\PySide6", "$Standalone\python\shiboken6", "$Standalone\python\Scripts",
            "$Standalone\python\bin", "/XF", "*.pyc", "*.cmake", "*.lib", "direct_url.json", "RECORD", "INSTALLER", "REQUESTED")
        Get-ChildItem "$lookdev\standalone\python" -Directory -Filter "*.dist-info" |
            Where-Object { $_.Name -match '^(PySide6|shiboken6)' } | Remove-Item -Recurse -Force
        # GLUT and GLE, which PyOpenGL's Windows wheel adds and nothing here uses
        Remove-Item "$lookdev\standalone\python\OpenGL\DLLS" -Recurse -Force -ErrorAction SilentlyContinue
        # USD's Python command-line scripts start with the build's interpreter path; MoonRay Lookdev does not use them
        foreach ($script in Get-ChildItem "$lookdev\standalone\bin" -File | Where-Object { $_.Extension -eq "" }) {
            $head = [IO.File]::ReadAllText($script.FullName).Substring(0, 2)
            if ($head -eq "#!") { Remove-Item $script.FullName, "$($script.FullName).cmd" -ErrorAction SilentlyContinue }
        }
        Write-Launcher "$lookdev\bin\moonray_lookdev.cmd" "moonray_lookdev"
        $roots += $lookdev
        $toolComponents += "lookdev"
        Write-Host "MoonRay Lookdev: $Standalone"
    } elseif ($Standalone -or (Test-Path "$Tools\moonray_lookdev")) {
        Write-Warning "MoonRay Lookdev left out: it needs -Standalone and QuiltiX in -Tools"
    }
}

# license texts, in {app}\licenses whatever the components: each dependency's own from its sources, then
# those of the runtimes and Python packages the install carries
$licenses = Join-Path $app "licenses"
$licenseFile = '^(LICEN[CS]E|COPYING|COPYRIGHT|NOTICE)([._-].*)?$|^license\.terms$'
function Add-License([string]$name, [string[]]$paths) {
    $to = Join-Path $licenses $name
    New-Item -ItemType Directory -Force $to | Out-Null
    foreach ($p in $paths) { Copy-Item -LiteralPath $p $to -Force }
}
if (-not $LicenseSources) { Write-Warning "no -LicenseSources: the installer will carry no dependency license texts" }
foreach ($dir in $LicenseSources | ForEach-Object { Get-ChildItem $_ -Directory } | Where-Object { $_.Name -notmatch '-(stamp|build|tmp)$' }) {
    $found = @(Get-ChildItem $dir.FullName -File | Where-Object { $_.Name -match $licenseFile })
    if (-not $found) { $found = @(Get-ChildItem "$($dir.FullName)\LICENSES" -File -ErrorAction SilentlyContinue) }
    if ($found) { Add-License $dir.Name $found.FullName; continue }
    $luaH = Join-Path $dir.FullName "src\lua.h"
    if (-not (Test-Path $luaH)) { Write-Warning "no license text in $($dir.FullName)"; continue }
    # Lua's notice closes lua.h, as a comment block
    $notice = [regex]::Match([IO.File]::ReadAllText($luaH), '(?s)\* (Copyright \(C\).*?SOFTWARE\.)').Groups[1].Value
    if (-not $notice) { throw "no license notice in $luaH" }
    New-Item -ItemType Directory -Force "$licenses\$($dir.Name)" | Out-Null
    [IO.File]::WriteAllText("$licenses\$($dir.Name)\LICENSE", ([regex]::Replace($notice, '(?m)^\s*\* ?', "") + "`r`n"))
}
# the libraries those dependencies carry or download themselves, from a superbuild's source folder
# (<work root>\src\<profile>) and its build folder (<work root>\build\<profile>\work)
$carried = [ordered]@{
    "yaml-cpp"   = "opencolorio\ext\build\yaml-cpp\src\yaml-cpp_install"
    "pystring"   = "opencolorio\ext\build\pystring\src\pystring_install"
    "minizip-ng" = "opencolorio\ext\build\libminizip-ng\src\minizip-ng_install"
    "libwebp"    = "openimageio\deps\WebP"
    "robin-map"  = "openimageio\deps\Robinmap"
    "openjph"    = "openexr\external\OpenJPH"
    "libdeflate" = "openexr\external\deflate"
    "onednn"     = "oidn\external\mkl-dnn"
}
foreach ($sources in $LicenseSources | Where-Object { Test-Path "$_\openusd" }) {
    $sources = (Resolve-Path $sources).Path
    $built = Join-Path (Split-Path (Split-Path $sources)) "build\$(Split-Path $sources -Leaf)\work"
    foreach ($name in $carried.Keys) {
        $found = @("$sources\$($carried[$name])", "$built\$($carried[$name])" | Where-Object { Test-Path $_ } |
            Get-ChildItem -File | Where-Object { $_.Name -match $licenseFile })
        if ($found) { Add-License $name $found.FullName } else { Write-Warning "no license text for $name" }
    }
}
if (Test-Path "$app\bin\moonray_gui.exe") { Add-License "imgui" "$PSScriptRoot\licenses\imgui.txt" }
# Qt 5 (arras_render) and PySide6 (MoonRay Tools), used under the LGPL 3, which builds on the GPL 3
Add-License "Qt" @("$PSScriptRoot\licenses\LGPL-3.0.txt", "$PSScriptRoot\licenses\GPL-3.0.txt")
if (Test-Path "$app\python\runtime\LICENSE.txt") { Add-License "Python" "$app\python\runtime\LICENSE.txt" }
$tcl = @(Get-ChildItem "$app\python\runtime\tcl" -Recurse -Filter "license.terms" -ErrorAction SilentlyContinue)
if ($tcl) { Add-License "Tcl-Tk" $tcl[0].FullName }
foreach ($site in "$render\python\lib\python3.13", "$lookdev\python\lib\python3.13", "$lookdev\standalone\python") {
    foreach ($dist in Get-ChildItem $site -Directory -Filter "*.dist-info" -ErrorAction SilentlyContinue) {
        $texts = @(Get-ChildItem $dist.FullName -Recurse -File | Where-Object { $_.Name -match $licenseFile })
        if ($texts) { Add-License ($dist.Name -replace '-[^-]+\.dist-info$', '') $texts.FullName }
    }
}
if (Test-Path "$lookdev\python\lib\python3.13\QuiltiX\LICENSE") { Add-License "QuiltiX" "$lookdev\python\lib\python3.13\QuiltiX\LICENSE" }
# the PyOpenGL wheel has no license file; this one is from its source distribution
if (Test-Path "$lookdev\standalone\python\OpenGL") { Add-License "PyOpenGL" "$PSScriptRoot\licenses\PyOpenGL.txt" }
Write-Host ("licenses: {0} components" -f @(Get-ChildItem $licenses -Directory).Count)

# nothing that names this machine or its user, and no absolute path to the build in a text file (it would
# point nowhere once installed)
$latin1 = [Text.Encoding]::GetEncoding(28591)
$private = @($env:USERPROFILE, "\Users\$env:USERNAME\", "/Users/$env:USERNAME/") | Where-Object { $_ }
$buildPaths = @($Core, $Core.Replace("\", "/")) + @($supported.houdini | ForEach-Object { $p = $HoudiniPattern -f $_.version; $p; $p.Replace("\", "/") })
$buildPaths += @($Tools, $Standalone) | Where-Object { $_ } | ForEach-Object { $_; $_.Replace("\", "/") }
$textTypes = '\.(json|in|cmake|sh|cmd|bat|ps1|py|txt|cfg|pth|usda|sessiondef|xml|ini|lua|rdla|md|mtlx)$'
$problems = @()
foreach ($f in $roots | ForEach-Object { Get-ChildItem $_ -Recurse -File }) {
    $bytes = [IO.File]::ReadAllBytes($f.FullName)
    $ascii = $latin1.GetString($bytes)
    $wide = [Text.Encoding]::Unicode.GetString($bytes)
    $rel = $f.FullName.Substring($stage.Length + 1)
    foreach ($p in $private) {
        if ($ascii.IndexOf($p, [StringComparison]::OrdinalIgnoreCase) -ge 0 -or $wide.IndexOf($p, [StringComparison]::OrdinalIgnoreCase) -ge 0) { $problems += "user path in $rel" }
    }
    if ($f.Name -match $textTypes) {
        foreach ($p in $buildPaths) { if ($ascii.IndexOf($p, [StringComparison]::OrdinalIgnoreCase) -ge 0) { $problems += "build path in $rel" } }
    }
}
if ($problems) { $problems | Sort-Object -Unique | Select-Object -First 30 | ForEach-Object { Write-Host "  $_" }; throw "$(@($problems | Sort-Object -Unique).Count) file(s) name this machine" }

# the MoonRay release, then the port's own release number (tag v2026.29.1-windows.2 -> 2026.29.1.2)
$appVersion = $supported.moonray.TrimStart("v") + ".$($supported.port_release)"
[IO.File]::WriteAllText("$stage\version.iss", (@(
    "#define AppVersion `"$appVersion`""
    "#define MinWindowsBuild `"$($supported.windows.min_build)`""
) -join "`r`n") + "`r`n")
[IO.File]::WriteAllText("$stage\houdini.iss", (@(
    "[Components]"
    "Name: `"houdini`"; Description: `"Houdini integration`"; Types: full"
) + $components + @("", "[InstallDelete]") + $stale + @("", "[Files]") + $files + @(
    ""
    "[Code]"
    "function HoudiniVersions: String;"
    "begin"
    "  Result := '$($versions -join ";")';"
    "end;"
) -join "`r`n") + "`r`n")
$toolsIss = @()
if ($toolComponents) {
    $toolsIss += @(
        "[Components]"
        "Name: `"tools`"; Description: `"MoonRay Tools`"; Types: full"
        "Name: `"tools\render`"; Description: `"MoonRay Render: render scenes from a window, interactively or to EXR`"; Types: full"
    )
    if ($toolComponents -contains "lookdev") {
        $toolsIss += "Name: `"tools\lookdev`"; Description: `"MoonRay Lookdev: build MaterialX looks in QuiltiX, rendered by MoonRay`"; Types: full"
    }
    $toolsIss += @(
        ""
        "[Files]"
        "Source: `"$render\*`"; DestDir: `"{app}`"; Components: tools\render tools\lookdev; Flags: ignoreversion recursesubdirs createallsubdirs"
    )
    if ($toolComponents -contains "lookdev") {
        $toolsIss += "Source: `"$lookdev\*`"; DestDir: `"{app}`"; Components: tools\lookdev; Flags: ignoreversion recursesubdirs createallsubdirs"
    }
    $toolsIss += @(
        ""
        "[Icons]"
        "Name: `"{group}\MoonRay Render`"; Filename: `"{app}\python\runtime\pythonw.exe`"; Parameters: `"-m moonray_render`"; WorkingDir: `"{userdocs}`"; Components: tools\render"
    )
    if ($toolComponents -contains "lookdev") {
        $toolsIss += "Name: `"{group}\MoonRay Lookdev`"; Filename: `"{app}\python\runtime\pythonw.exe`"; Parameters: `"-m moonray_lookdev`"; WorkingDir: `"{userdocs}`"; Components: tools\lookdev"
    }
    # offered in Open with for scenes; the default program for them is left alone
    $toolsIss += @(
        ""
        "[Registry]"
        "Root: HKA; Subkey: `"Software\Classes\MoonRay.Scene`"; ValueType: string; ValueData: `"MoonRay scene`"; Components: tools\render; Flags: uninsdeletekey"
        "Root: HKA; Subkey: `"Software\Classes\MoonRay.Scene\shell\open`"; ValueType: string; ValueName: `"FriendlyAppName`"; ValueData: `"MoonRay Render`"; Components: tools\render"
        "Root: HKA; Subkey: `"Software\Classes\MoonRay.Scene\shell\open\command`"; ValueType: string; ValueData: `"`"`"{app}\python\runtime\pythonw.exe`"`" -m moonray_render `"`"%1`"`"`"; Components: tools\render"
        "Root: HKA; Subkey: `"Software\Classes\.rdla`"; Components: tools\render; Flags: uninsdeletekeyifempty"
        "Root: HKA; Subkey: `"Software\Classes\.rdla\OpenWithProgids`"; ValueType: string; ValueName: `"MoonRay.Scene`"; ValueData: `"`"; Components: tools\render; Flags: uninsdeletevalue uninsdeletekeyifempty"
        "Root: HKA; Subkey: `"Software\Classes\.rdlb`"; Components: tools\render; Flags: uninsdeletekeyifempty"
        "Root: HKA; Subkey: `"Software\Classes\.rdlb\OpenWithProgids`"; ValueType: string; ValueName: `"MoonRay.Scene`"; ValueData: `"`"; Components: tools\render; Flags: uninsdeletevalue uninsdeletekeyifempty"
    )
}
[IO.File]::WriteAllText("$stage\tools.iss", ($toolsIss -join "`r`n") + "`r`n")
$size = ($roots | ForEach-Object { Get-ChildItem $_ -Recurse -File } | Measure-Object Length -Sum).Sum
"staged: {0:N0} files, {1:N0} MB, Houdini {2}, tools: {3}" -f @($roots | ForEach-Object { Get-ChildItem $_ -Recurse -File }).Count, ($size / 1MB),
    (($versions | ForEach-Object { $_.Split("=")[0] }) -join ", "), $(if ($toolComponents) { $toolComponents -join ", " } else { "none" })
if ($NoCompile) { return }

if (-not $Iscc) {
    foreach ($key in "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Inno Setup 7_is1",
                     "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Inno Setup 6_is1",
                     "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\Inno Setup 6_is1") {
        $dir = (Get-ItemProperty $key -ErrorAction SilentlyContinue).InstallLocation
        if ($dir -and (Test-Path "$dir\ISCC.exe")) { $Iscc = "$dir\ISCC.exe"; break }
    }
    if (-not $Iscc) { $Iscc = (Get-Command ISCC.exe -ErrorAction SilentlyContinue).Source }
    if (-not $Iscc) { throw "Inno Setup not found: install it (https://jrsoftware.org) or pass -Iscc" }
}
& $Iscc /Q "/DStage=$stage" "/O$Out" "$PSScriptRoot\moonray.iss"
if ($LASTEXITCODE -ne 0) { throw "Inno Setup failed ($LASTEXITCODE)" }
Get-ChildItem $Out -Filter "*.exe" | Sort-Object LastWriteTime | Select-Object -Last 1 |
    ForEach-Object { "installer: {0} ({1:N0} MB)" -f $_.FullName, ($_.Length / 1MB) }
