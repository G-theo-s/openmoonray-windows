# MoonRay for Windows

A native Windows build of MoonRay: the renderer and its tools, Arras local sessions, the Hydra render
delegate and the Houdini integration. It is built with clang-cl against the MSVC ABI; nothing runs under
WSL or Cygwin.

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

The installer is not code-signed yet: Windows shows "Windows protected your PC" the first time; choose
**More info**, then **Run anyway**. Uninstalling removes everything it installed, including the Houdini
packages.

This is an unofficial port: it is not affiliated with or endorsed by DreamWorks Animation or the Academy
Software Foundation.

## Building

See [building/Windows/windows_build.md](../building/Windows/windows_build.md).

## What is in this folder

| Path | Contents |
|---|---|
| `cmake/` | CMake injected into every MoonRay project on Windows (`winport_prelude.cmake`), find modules, the executable manifest |
| `compat/include/` | POSIX headers MoonRay uses, implemented on the C runtime and Win32 |
| `houdini/` | The Houdini layer's build and package |
| `installer/` | The Windows installer: `stage.ps1` lays out an installed MoonRay and its Houdini packages and compiles `moonray.iss` with Inno Setup |
| `supported.json` | The supported Windows, CPU, GPU and Houdini versions, read by the build and the installer |
| `THIRD-PARTY.md` | The third-party software a Windows build downloads and an install includes, with licenses |

Changes to MoonRay's own sources are in the sub-repositories, one commit per repository.

## License

Apache License 2.0, as MoonRay.
