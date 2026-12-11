# Third-party software in the Windows build

MoonRay's own third-party notices are in [THIRD-PARTY.md](../THIRD-PARTY.md). This file lists what the Windows
build adds: the dependencies `building/Windows` downloads and builds, and the runtime files a Windows install
carries next to MoonRay. Each component keeps its own license; an install has every license text in its
`licenses` folder.

None of these sources are part of this repository: `building/Windows/CMakeLists.txt` downloads each one from the
address listed there and checks it against a SHA-256.

## Libraries built by building/Windows

| Component | Version | License |
|---|---|---|
| Boost | 1.85.0 | Boost Software License 1.0 |
| c-blosc | 1.21.6 | BSD-3-Clause |
| curl | 8.19.0 | curl license (MIT-style) |
| Embree | 4.3.3 | Apache-2.0 |
| Expat | 2.6.4 | MIT |
| fmt | 11.2.0 | MIT |
| FreeType | 2.13.3 | FreeType License |
| GLFW | 3.4 | zlib |
| Dear ImGui | 1.92.6 | MIT |
| Imath | 3.1.12 | BSD-3-Clause |
| JsonCpp | 1.9.6 | MIT |
| libdeflate | 1.24 | MIT |
| libjpeg-turbo | 3.0.4 | IJG License and BSD-3-Clause |
| libmicrohttpd | 1.0.1 | LGPL-2.1-or-later (dynamically linked) |
| libpng | 1.6.59 | PNG Reference Library License v2 |
| LibTIFF | 4.7.0 | LibTIFF license (BSD-style) |
| log4cplus | 2.1.2 | Apache-2.0 and BSD-2-Clause |
| Lua | 5.4.6 | MIT |
| MaterialX | 1.39.5 | Apache-2.0 |
| minizip-ng | 4.0.10 | zlib |
| oneTBB | 2022.1.0 | Apache-2.0 |
| OpenColorIO | 2.5.2 | BSD-3-Clause |
| OpenEXR | 3.4.16 | BSD-3-Clause |
| Open Image Denoise | 2.3.3 | Apache-2.0 |
| OpenImageIO | 2.5.18.0 | Apache-2.0 |
| OpenSubdiv | 3.6.1 | Modified Apache 2.0 (Pixar) |
| OpenUSD | 26.05 | Modified Apache 2.0 (Tomorrow Open Source Technology License) |
| OpenVDB | 13.1.0 | Apache-2.0 |
| pystring | 1.1.5 | BSD-3-Clause |
| Random123 | 1.14.0 | BSD-3-Clause |
| robin-map | 1.3.0 | MIT |
| yaml-cpp | 0.8.0 | MIT |
| zlib | 1.3.2 | zlib |

Used to build only, not installed: CppUnit 1.15.1 (LGPL-2.1, for unit tests), the OptiX 7.6 headers (NVIDIA
OptiX SDK license; each header is BSD-3-Clause or NVIDIA proprietary), LLVM/clang 20.1.8 (Apache-2.0 with LLVM
exceptions), ISPC 1.21.1 (BSD-3-Clause), WinFlexBison 2.5.25 (GPL-3.0, generator only; its output is not
covered).

## Runtime files a Windows install includes

| Component | Version | License | Source |
|---|---|---|---|
| Qt (Core, Gui, Widgets, Script, Windows platform and style plugins), for `arras_render` | 5.15.2 | LGPL-3.0 (dynamically linked, unmodified) | https://download.qt.io/archive/qt/5.15/5.15.2/single/ |
| Python embeddable package, for the Python tools | 3.13.12 | Python Software Foundation License | https://www.python.org/downloads/release/python-31312/ |
| Tcl/Tk and tkinter, for `rdla_gui` | 8.6 | Tcl/Tk license (BSD-style) | https://www.tcl-lang.org/software/tcltk/ |
| NVIDIA CUDA Runtime (`cudart64_12.dll`), for XPU mode and OptiX | 12 | NVIDIA CUDA Toolkit EULA, redistributable runtime | https://developer.nvidia.com/cuda-toolkit |
| Microsoft Visual C++ runtime | 14 (2022) | Microsoft Visual Studio redistributable license | https://learn.microsoft.com/cpp/windows/latest-supported-vc-redist |

The LGPL libraries (Qt, libmicrohttpd) are separate DLLs, unmodified, which you may replace with your own builds
of the same version. Their complete source is available from the addresses above and from
`building/Windows/CMakeLists.txt`.

## MoonRay Tools (optional installer components)

MoonRay Render and MoonRay Lookdev are Python applications. The standalone Hydra layer that MoonRay Lookdev
runs on (`winport/standalone`) is built from source, the Python packages are installed from PyPI.

| Component | Version | License | Source |
|---|---|---|---|
| OpenUSD, with usdview's Roboto fonts | 26.05 | Modified Apache 2.0 (Tomorrow Open Source Technology License); fonts Apache-2.0 | https://github.com/PixarAnimationStudios/OpenUSD |
| MaterialX | 1.39.5 | Apache-2.0 | https://github.com/AcademySoftwareFoundation/MaterialX |
| OpenSubdiv | 3.6.1 | Modified Apache 2.0 (Tomorrow Open Source Technology License) | https://github.com/PixarAnimationStudios/OpenSubdiv |
| Vulkan loader and headers | 1.4.321 | Apache-2.0 (headers Apache-2.0 or MIT) | https://github.com/KhronosGroup/Vulkan-Loader |
| QuiltiX | 0.8.0 (c83f929) | Apache-2.0 | https://github.com/PrismPipeline/QuiltiX |
| NodeGraphQt-QuiltiX-fork | 0.7.0 | MIT | https://pypi.org/project/NodeGraphQt-QuiltiX-fork/ |
| PySide6 (Essentials) and shiboken6 | 6.8.3 | LGPL-3.0 (unmodified) | https://pypi.org/project/PySide6-Essentials/ |
| PyOpenGL | 3.1.10 | BSD-3-Clause | https://pypi.org/project/PyOpenGL/ |
| QtPy | 2.4.3 | MIT | https://pypi.org/project/QtPy/ |
| pluggy | 1.7.0 | MIT | https://pypi.org/project/pluggy/ |
| packaging | 26.4 | Apache-2.0 or BSD-2-Clause | https://pypi.org/project/packaging/ |

PySide6 and shiboken6 are installed as published, so they can be replaced with other builds of the same version.

## Files in this repository from other projects

| File | From | License |
|---|---|---|
| `moonray/hydra/hdMoonray/plugin/adapters/compat/usdImagingDataSourceMaterial2505.*` | OpenUSD 25.05, `pxr/usdImaging/usdImaging/dataSourceMaterial.cpp`, renamed and trimmed | Modified Apache 2.0 (Tomorrow Open Source Technology License) |
| `winport/compat/openssl_sha1/sha1.cc` | written for this port (SHA-1 per FIPS 180-4) | Apache-2.0 |
