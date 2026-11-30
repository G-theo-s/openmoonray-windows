# Building MoonRay on Windows

Start with reading the [general build instructions](../general_build).

---
## Base Requirements
- Windows 10 version 1903 or later, or Windows 11, x64, on a CPU with AVX2
- Visual Studio 2022 Build Tools with the **Desktop development with C++** workload (it includes CMake and
  Ninja)
- Python 3.13 from python.org, with the default options (the `py` launcher and tcl/tk)
- Git and [Git LFS](https://git-lfs.com/), with Windows **Developer Mode** on so that Git can create the
  symbolic links the repositories contain
- Optional, for XPU mode and the OptiX denoiser: an NVIDIA GPU and the CUDA Toolkit 12
- Optional, for the Houdini integration: Houdini 22.0.429 or later, or 21.0.512 or later
- Recommended: Windows long paths enabled (`LongPathsEnabled`). Without them the build folder path must be
  35 characters or fewer, which the folders below are.

Run every command below in a **x64 Native Tools Command Prompt for VS 2022**.

---
### Step 1. Create the folders
```bat
mkdir C:\MoonRay
cd C:\MoonRay
mkdir installs build build-deps
```

---
### Step 2. Check out the OpenMoonRay source
```bat
cd C:\MoonRay
git clone -c core.symlinks=true --recurse-submodules <repository> openmoonray
```

---
### Step 3. Build the dependencies
This downloads, builds and installs the dependencies into `C:\MoonRay\installs`, and the tools the MoonRay
build uses (clang-cl, ISPC, WinFlexBison). Every download is checked against a SHA-256. It takes a few hours
the first time.
```bat
cd C:\MoonRay\build-deps
cmake -G Ninja ..\openmoonray\building\Windows
cmake --build .
```
If Python 3.13 is not found through the `py` launcher, add `-DPythonRoot=<Python 3.13 folder>` to the first
command. `-DJobs=<n>` limits the parallel jobs.

---
### Step 4. Build MoonRay
Without the CUDA Toolkit, use the `windows-release-cpu` preset instead.
```bat
cd C:\MoonRay\openmoonray
cmake --preset windows-release
cmake --build --preset windows-release
```
MoonRay is installed in `C:\MoonRay\installs\openmoonray`.

---
### Step 5. Build the Houdini integration (optional)
For each Houdini version, from `winport\houdini`. The newest installed build of that version is used; set
`-DHOUDINI_INSTALL_DIR=<folder>` on the first command to choose another.
```bat
cd C:\MoonRay\openmoonray\winport\houdini
cmake --preset houdini-22.0
cmake --build --preset houdini-22.0
```
This writes `C:\MoonRay\installs\houdini-22.0\moonray.json`. Copy it into
`%USERPROFILE%\Documents\houdini22.0\packages`, or point `HOUDINI_PACKAGE_DIR` at its folder.

To build the installer from these installs (needs [Inno Setup](https://jrsoftware.org/isinfo.php) 6.3 or
later), run this in PowerShell; it writes `C:\MoonRay\installer\MoonRay-<version>-windows-x64-setup.exe`:
```bat
powershell -ExecutionPolicy Bypass -File C:\MoonRay\openmoonray\winport\installer\stage.ps1 -Core C:\MoonRay\installs\openmoonray
```

---
### Step 6. Run/Test
```bat
C:\MoonRay\installs\openmoonray\scripts\setup.bat
cd C:\MoonRay\openmoonray\testdata
moonray_gui -exec_mode xpu -info -in curves.rdla
```

HOUDINI:
Start Houdini and switch to the Solaris desktop. In the Solaris network editor, place a Sphere, then in the
viewport click on "Persp" and select "Moonray"; this should trigger rendering. The MoonRay shelf adds a render
setup, materials and the MoonRay LOPs.

---
### Step 7. Post-build/install Cleanup
```bat
rmdir /s /q C:\MoonRay\build C:\MoonRay\build-deps
```
