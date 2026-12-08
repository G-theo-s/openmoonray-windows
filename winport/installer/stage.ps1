# Copyright 2026 theo-s | Gramoria
# SPDX-License-Identifier: Apache-2.0
<#
.SYNOPSIS
  Builds the Windows installer from an installed MoonRay (windows_build.md step 4) and its Houdini packages
  (step 5): lays the files out as they install, checks them, then compiles moonray.iss with Inno Setup 6.3+.
.EXAMPLE
  winport\installer\stage.ps1 -Core C:\MoonRay\installs\openmoonray
  # Houdini packages are read from C:\MoonRay\installs\houdini-<version>; the installer is written to
  # C:\MoonRay\installer
#>
param(
    [Parameter(Mandatory = $true)][string]$Core,
    [string]$HoudiniPattern = "",   # folder of each Houdini package, {0} = version; default <Core>\..\houdini-{0}    [string]$Out = "",              # default <Core>\..\..\installer
    [string]$Iscc = "",             # Inno Setup compiler; found from the registry when empty
    [switch]$NoCompile
)
$ErrorActionPreference = "Stop"
$winport = Split-Path $PSScriptRoot -Parent
$source = Split-Path $winport -Parent
$Core = (Resolve-Path $Core).Path
if (-not (Test-Path "$Core\bin\moonray.exe")) { throw "$Core is not an installed MoonRay (no bin\moonray.exe)" }
if (-not $HoudiniPattern) { $HoudiniPattern = Join-Path (Split-Path $Core -Parent) "houdini-{0}" }if (-not $Out) { $Out = Join-Path (Split-Path (Split-Path $Core -Parent) -Parent) "installer" }
$supported = Get-Content "$winport\supported.json" -Raw | ConvertFrom-Json
$stage = Join-Path $Out "stage"
$app = Join-Path $stage "app"

function Copy-Tree([string]$from, [string]$to) {
    & robocopy.exe $from $to /E /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "copying $from to $to failed (robocopy $LASTEXITCODE)" }
    $global:LASTEXITCODE = 0   # 1 to 7 mean files were copied
}

if (Test-Path $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
New-Item -ItemType Directory -Force $app | Out-Null
Write-Host "core: $Core"
Copy-Tree $Core $app
Copy-Item "$source\LICENSE" "$app\LICENSE"
Copy-Item "$source\THIRD-PARTY.md" "$app\THIRD-PARTY.md"
Copy-Item "$winport\THIRD-PARTY.md" "$app\THIRD-PARTY-WINDOWS.md"

# Houdini packages: the installer fills in the two install paths of moonray.json, and the Houdini whose
# hython runs usd_mipmap_images
$components = @(); $files = @(); $versions = @()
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
    $versions += "$($h.version)=$($h.min_build)"
}

# nothing that names this machine or its user, and no absolute path to the build in a text file (it would
# point nowhere once installed)
$latin1 = [Text.Encoding]::GetEncoding(28591)
$private = @($env:USERPROFILE, "\Users\$env:USERNAME\", "/Users/$env:USERNAME/") | Where-Object { $_ }
$buildPaths = @($Core, $Core.Replace("\", "/")) + @($supported.houdini | ForEach-Object { $p = $HoudiniPattern -f $_.version; $p; $p.Replace("\", "/") })
$textTypes = '\.(json|in|cmd|bat|ps1|py|txt|cfg|pth|usda|sessiondef|xml|ini|lua|rdla|md)$'
$problems = @()
foreach ($f in Get-ChildItem $app -Recurse -File) {
    $bytes = [IO.File]::ReadAllBytes($f.FullName)
    $ascii = $latin1.GetString($bytes)
    $wide = [Text.Encoding]::Unicode.GetString($bytes)
    $rel = $f.FullName.Substring($app.Length + 1)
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
) + $components + @("", "[Files]") + $files + @(
    ""
    "[Code]"
    "function HoudiniVersions: String;"
    "begin"
    "  Result := '$($versions -join ";")';"
    "end;"
) -join "`r`n") + "`r`n")
$size = (Get-ChildItem $app -Recurse -File | Measure-Object Length -Sum).Sum
"staged: {0:N0} files, {1:N0} MB, Houdini {2}" -f @(Get-ChildItem $app -Recurse -File).Count, ($size / 1MB), (($versions | ForEach-Object { $_.Split("=")[0] }) -join ", ")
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
