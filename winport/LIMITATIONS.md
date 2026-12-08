# Known limitations

What the Windows port does not do yet, or does differently from Linux. Each item says what happens on
Windows today and how it could be closed. Deliberate differences, such as the Hydra delegate's texture
conversion, are listed under "Differences from Linux" in the build guide instead.

## Linux-only features

**Arras resource limits (cgroups).** `arras4_node --use-cgroups`, `--enforce-memory`, `--loan-memory` and
`--enforce-cpu` rely on Linux control groups. On Windows, as on macOS, they are ignored: a computation is
not held to its memory or core allocation. Windows job objects can limit both (the node already puts
each computation in a job object) and are the natural replacement.

**rez packaging in Arras.** Sessions that resolve their computations with rez run a baked context
under `/bin/bash`. On Windows, run computations in the node's own environment: `--current-env` for
`arras_render`, packaging system `current-environment` or `none` in a session definition.

**CPU socket and NUMA topology.** MoonRay reads the machine's topology from `/proc/cpuinfo` and
`/sys/devices/system/node`. On Windows, as on macOS, every machine is treated as one socket and one NUMA
node: renders use every core, but socket affinity and NUMA-local memory have no effect on multi-socket
machines. `GetLogicalProcessorInformationEx` and `VirtualAllocExNuma` provide what is needed.

## Mixed-OS Arras clusters

A cluster's machines must all run the same operating system. A session definition names each
computation's library by its file name (`libcomputation_progmcrt.so` on Linux,
`computation_progmcrt.dll` on Windows), so a definition only loads on the system it was written for. Accepting the library's base name
and resolving the file locally would lift this. The message format uses fixed-width little-endian
types and should not stand in the way, but a mixed cluster has not been tested.

## hd_render and hd_usd2rdl

The Hydra delegate is built from the open upstream pull requests hdMoonray#14 and #15 (Hydra 2, USD
26.05), which Houdini 22 needs. hdMoonray#14 removes `hd_render` and `hd_usd2rdl`, so neither is built.
Houdini's `husk` renders USD with the delegate instead. The tests that use them cannot run: the
`hd_render` RATS test and the materialx_shaders PaTS tests, which convert their USD scenes with
`hd_usd2rdl`.

## Not ported yet

**Open Image Denoise on CUDA.** OIDN runs on the CPU. GPU denoising uses OptiX.

**render_profile_viewer** runs on a Python 3 the user provides, with PyQt5, PyQtChart, numpy and
OpenImageIO. The other Python tools run on the bundled Python.
