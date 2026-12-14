# MoonRay for Windows

> **Beta.** This branch is built on DreamWorks' Next Release (OpenMoonRay/openmoonray#333), which is not
> merged into MoonRay's main repository yet and may still change. The latest stable release is
> [release 3](https://github.com/G-theo-s/openmoonray-windows/releases/tag/v2026.29.1-windows.3).

A native Windows build of MoonRay: the renderer and its tools, Arras local and distributed sessions, the
Hydra render delegate and the Houdini integration. It is built with clang-cl against the MSVC ABI; nothing
runs under WSL or Cygwin.

## Supported

<!-- supported:begin -->
| | |
|---|---|
| MoonRay | v2026.29.1 |
| Windows | Windows 10 version 1903 or later, or Windows 11, x64 |
| CPU | x86-64 with AVX2 |
| GPU (optional) | NVIDIA GPU with driver 527.41 or later (CUDA 12), for XPU mode and the OptiX denoiser |
| Houdini | 22.0.429 or later, 21.0.512 or later |
<!-- supported:end -->

## Installing

Download `MoonRay-<version>-windows-x64-setup.exe` from the Releases page and run it. It installs MoonRay in
`C:\Program Files\MoonRay` and, for each supported Houdini version installed on the computer, registers
MoonRay with Houdini (a `moonray.json` package in that version's `packages` folder). Start Houdini, open
Solaris, and pick **Moonray** as the viewport renderer; the MoonRay shelf adds render settings, materials and
the MoonRay LOPs. For the command line, use **MoonRay Command Prompt** in the Start menu.

The package is registered for the account the installer runs as. To use MoonRay in Houdini from another account,
copy `houdini\<version>\moonray.json` from the install folder to `houdini<version>\packages` in that account's
Documents.

MoonRay Render, which renders `.rdla` and `.rdlb` scenes, and MoonRay Lookdev, a look development tool for USD
assets, are part of a full install and have their own Start menu entries.

The installer is not code-signed yet: Windows shows "Windows protected your PC" the first time; choose
**More info**, then **Run anyway**. Uninstalling removes everything it installed, including the Houdini
packages.

This is an unofficial port: it is not affiliated with or endorsed by DreamWorks Animation or the Academy
Software Foundation.

## Known limitations

See [LIMITATIONS.md](LIMITATIONS.md): what does not work on Windows yet, or works differently from Linux.

## Rendering on several machines (Arras)

Arras splits one frame across several machines and merges the result as it renders. The commands are
DreamWorks' own; run them from the **MoonRay Command Prompt**.

- Coordinator, on one machine: minicoord needs Python 3 with `tornado` and `requests`
  (`pip install tornado requests`), then `cd /d "%OMR_ROOT%\python\minicoord"` and `python -i run.py` (port 8888).
- Each render machine: `arras4_node --coordinator-host <coordinator> --coordinator-port 8888 --no-consul`.
  Several nodes may run on one machine; give each a share of the cores with `--cores`.
- Render: `arras_render --host <coordinator> --port 8888 --num-mcrt 2 --current-env --rdl scene.rdla`. The scene and
  its textures must be at the same path on every machine.

The coordinator counts 16 GB for each process: one per `--num-mcrt`, one to dispatch and one to merge. If it answers
"Insufficient resources" although the machines have enough memory for the scene, start the nodes with a larger
`--memory`, for example `--memory 64g`. On Windows the value is not enforced.

Every render machine must accept incoming connections for `arras4_node.exe`, `arras4_router.exe` and
`execComp.exe`, including from the machine itself: allow them in Windows Defender Firewall and in any other
firewall installed. Arras is meant for a trusted studio network.

## Building

Build the dependencies and MoonRay with the superbuild first, steps 1 to 3 of
[Building MoonRay on Windows](../building/Windows/README.md). That is a complete MoonRay for the command line.
The steps below add what the installer ships. They build on the `windows-vfx2026-xpu` profile and run in the same
**x64 Native Tools Command Prompt for VS 2022**, from the checkout root, with the same `MOONRAY_WORK_ROOT`:

```bat
set MOONRAY_WORK_ROOT=C:\moonray-work
set OPTIX_ROOT=C:\optix-7.6.0
```

**1. The core**: MoonRay with the MaterialX shaders, `arras_render` and a bundled Python for the Python tools, in
`%MOONRAY_WORK_ROOT%\install\core`. It compiles MoonRay again, with several thousand shaders.

```bat
cd winport\core
cmake --preset core
cmake --build --preset core
```

**2. Houdini**, once per version. The newest installed build of that version is used; add
`-DHOUDINI_INSTALL_DIR=<folder>` to the first command to choose another.

```bat
cd ..\houdini
cmake --preset houdini-22.0
cmake --build --preset houdini-22.0
```

This writes `%MOONRAY_WORK_ROOT%\install\houdini-22.0\moonray.json`. Copy it into
`%USERPROFILE%\Documents\houdini22.0\packages`, or point `HOUDINI_PACKAGE_DIR` at its folder.

**3. The installer** needs [Inno Setup](https://jrsoftware.org/isinfo.php) 6.3 or later. It writes
`%MOONRAY_WORK_ROOT%\installer\MoonRay-<version>-windows-x64-setup.exe`:

```bat
cd ..\installer
powershell -ExecutionPolicy Bypass -File stage.ps1 -Core %MOONRAY_WORK_ROOT%\install\core ^
    -LicenseSources %MOONRAY_WORK_ROOT%\src\windows-vfx2026-xpu
```

MoonRay Render and MoonRay Lookdev are optional parts of the installer; `winport\standalone` (preset `standalone`)
builds the USD with imaging that MoonRay Lookdev runs on.

## What is in this folder

| Path | Contents |
|---|---|
| `cmake/` | CMake injected into every MoonRay project on Windows (`winport_prelude.cmake`), find modules, the executable manifest; `host/` for building against a host application's USD |
| `compat/include/` | POSIX headers MoonRay uses, implemented on the C runtime and Win32 |
| `core/` | The installer's core: MoonRay with the MaterialX shaders, `arras_render` and the bundled Python |
| `houdini/` | The Houdini layer's build and package |
| `standalone/` | OpenUSD with imaging and usdview, and the Hydra delegate on it, for MoonRay Lookdev |
| `usdMoonray/` | Generates the `usdMoonray` USD schema plugin with a host's own USD |
| `LIMITATIONS.md` | What does not work on Windows yet, or works differently from Linux |
| `installer/` | The Windows installer: `stage.ps1` lays out an installed MoonRay and its Houdini packages and compiles `moonray.iss` with Inno Setup |
| `supported.json` | The supported Windows, CPU, GPU and Houdini versions, read by the build and the installer |
| `THIRD-PARTY.md` | The third-party software a Windows build downloads and an install includes, with licenses |

Changes to MoonRay's own sources are in the sub-repositories.

## License

Apache License 2.0, as MoonRay.
