# Building MoonRay on Windows

Build MoonRay on 64-bit Windows 10 (1903 or later) or Windows 11, on a CPU with AVX2.
For an overview of profiles, presets, and directory layout, see
[Building MoonRay](../README.md).

## 1. Choose a profile

| Profile | Rendering / integration |
|---|---|
| `windows-vfx2026` | CY2026 standalone CPU |
| `windows-vfx2026-xpu` | CY2026 standalone CPU + CUDA/OptiX XPU |

XPU prerequisites are listed with its configuration commands below. The Hydra delegate
is built separately for each DCC; see [B046](../MAINTAINERS.md#b046) and
[6. Houdini](#6-houdini).

## 2. Prepare the host and source

Install:

- **Visual Studio 2022** (Build Tools or any edition) with the **Desktop development
  with C++** workload and the **C++ Clang tools for Windows** component. The workload
  includes CMake and Ninja. Alternatively, put LLVM 17 or newer on `PATH` for
  `clang-cl`.
- **Python 3.13** from [python.org](https://www.python.org/downloads/windows/), with
  the default options, which include the `py` launcher. The build copies it, without
  the packages installed into it, into its dependency installation; see
  [B041](../MAINTAINERS.md#b041).
- **Git** and **Git LFS**, with Windows **Developer Mode** on so that Git can create
  the symbolic links the repositories contain.

Enable Windows long paths, once, from an administrator PowerShell, then sign out and
back in:

```powershell
New-ItemProperty -Path HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem `
    -Name LongPathsEnabled -Value 1 -PropertyType DWORD -Force
```

Run every remaining command in an **x64 Native Tools Command Prompt for VS 2022**,
with `CC` and `CXX` unset. Clone MoonRay with its submodules, symbolic links and LFS
assets:

```bat
git lfs install
git config --global core.symlinks true
git clone --recurse-submodules -b windows https://github.com/G-theo-s/openmoonray-windows.git openmoonray
cd openmoonray
set MOONRAY_WORK_ROOT=C:\moonray-work
```

**Run all remaining commands from this checkout root.** Choose a short work-directory
path outside the checkout; the build creates its subdirectories.

## 3. Configure and build

Configure one of the profiles.

### Standalone CPU

```bat
set profile=windows-vfx2026
cmake -S building --preset %profile% -B %MOONRAY_WORK_ROOT%\build\%profile% ^
    -DMOONRAY_WORK_ROOT=%MOONRAY_WORK_ROOT%
```

### Standalone CUDA/OptiX XPU

XPU requires an NVIDIA GPU and compatible driver, the CUDA 12 toolkit, and OptiX 7.6 SDK
headers. The OptiX SDK requires an NVIDIA developer login and cannot be redistributed;
only its `include\` directory is needed. The toolkit sets the minimum driver version; see
[B054](../MAINTAINERS.md#b054).

The toolkit is found through `CUDA_PATH`, which its installer sets. For another one, add
`-DCUDAToolkit_ROOT=<CUDA folder>` to the command below. Set `OPTIX_ROOT` to the SDK
directory containing `include\optix.h`:

```bat
set profile=windows-vfx2026-xpu
cmake -S building --preset %profile% -B %MOONRAY_WORK_ROOT%\build\%profile% ^
    -DMOONRAY_WORK_ROOT=%MOONRAY_WORK_ROOT% ^
    -DOPTIX_ROOT=C:/optix-7.6.0
```

### Build the selected profile

Two options go on the configure command above, not on the build command: if the `py`
launcher does not find Python 3.13, add `-DMOONRAY_WINDOWS_PYTHON=<Python 3.13 folder>`.
Each dependency builds with as many parallel jobs as the machine has cores;
`-DMOONRAY_JOBS=<n>` lowers that.

```bat
cmake --build %MOONRAY_WORK_ROOT%\build\%profile% --target moonray
```

This downloads and builds dependencies, builds and installs MoonRay, and runs its
unit tests. MoonRay is installed to
`%MOONRAY_WORK_ROOT%\install\%profile%-moonray-release\` before the tests start, so
stopping the build during the tests leaves a complete installation.

## 4. Run MoonRay

The installation carries the dependency DLLs in its `bin` folder (see
[B052](../MAINTAINERS.md#b052)). Set up MoonRay's environment, then render a test scene:

```bat
call %MOONRAY_WORK_ROOT%\install\%profile%-moonray-release\scripts\setup.bat
cd testdata
moonray -info -in curves.rdla -out curves.exr
```

With an XPU profile, add `-exec_mode xpu` to render on the GPU.

## 5. Rebuild

To resume an interrupted build or rebuild after MoonRay source changes, repeat:

```bat
cmake --build %MOONRAY_WORK_ROOT%\build\%profile% --target moonray
```

Build logs are under `%MOONRAY_WORK_ROOT%\logs\%profile%\`.

### Optional development preset

For a direct MoonRay-only build, use the matching root preset from the checkout root.
It reuses installed dependencies but compiles MoonRay in a separate build directory:

```bat
cmake --preset %profile%-release
cmake --build --preset %profile%-release
```

### Clean rebuilds

After dependency or toolchain changes, remove these directories beneath
`MOONRAY_WORK_ROOT`, then configure and build again:

```text
build\<profile>\
build-moonray\<profile>-release\
install\<profile>-deps\
install\<profile>-moonray-release\
context\<profile>\
src\<profile>\
```

Keep `downloads\` and other profiles.

## 6. Houdini

The Houdini integration builds on the `windows-vfx2026-xpu` profile: build it first,
then follow steps 1 and 2 of [winport/README.md](../../winport/README.md#building).
