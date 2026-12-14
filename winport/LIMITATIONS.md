# Known limitations

What the Windows port does not do yet, or does differently from Linux. Each item says what happens on
Windows today and how it could be closed.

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

## Arras nodes on a network

As on Linux, `arras4_node` accepts connections from any machine that can reach its ports, without a password
or encryption. Run nodes on a trusted network only, and limit their ports to it in Windows Firewall. Renders in
Houdini and MoonRay Render do not start a node.

## Mixed-OS Arras clusters

A cluster's machines must all run the same operating system. A session definition names each
computation's library by its file name (`libcomputation_progmcrt.so` on Linux,
`computation_progmcrt.dll` on Windows), so a definition only loads on the system it was written for. Accepting the library's base name
and resolving the file locally would lift this. The message format uses fixed-width little-endian
types and should not stand in the way, but a mixed cluster has not been tested.

## hd_render and hd_usd2rdl

hdMoonray's Hydra 2 delegate no longer has `hd_render` and `hd_usd2rdl`, on any platform. Houdini's `husk`
renders USD with the delegate instead. The tests that use them cannot run: the `hd_render` RATS test and the
materialx_shaders PaTS tests, which convert their USD scenes with `hd_usd2rdl`.

## USD lights with Normalize on

This port follows UsdLux, as Karma does: a normalized light is divided by its area only. DreamWorks' delegate also
applies MoonRay's scene scale, which makes rect, disk, sphere, cylinder and spot lights about 3,200 times brighter
with the default scale. The same USD scene therefore renders differently with DreamWorks' own build. To get its
result, set `inputs:moonray:apply_scene_scale = 1` on the light. RDL scenes are not affected.

## Textures in USD scenes

MoonRay reads only tiled, mip-mapped textures (`.tx`). The Hydra delegate converts other images once, on first use,
and keeps the results in `%LOCALAPPDATA%\hdmoonray\txcache`, which can be deleted at any time. Set
`HDMOONRAY_TX_CACHE` to use another folder, or `HDMOONRAY_AUTO_TX=0` for DreamWorks' behaviour, without conversion.

## MoonRay Lookdev

- Ramp and list inputs cannot be edited, and light and trace sets are not exposed.
- OpenPBR is not available: MoonRay does not support it yet (OpenMoonRay/openmoonray#313).
- A MaterialX `image` node starts with a `float` output. Set its type to `color3` to plug it into a colour.

## Memory of textured glitter in XPU mode

On every platform, a material with glitter textures can need more than 30 GB of memory in XPU mode, where the other
modes need about 7 GB, and the render stops with an error or crashes when there is not enough. Render such scenes with
`-exec_mode vector`.

## Not ported yet

**Maya.** The Maya plugin is not built or supported on Windows yet. Export the scene to USD and open it in
MoonRay Lookdev or Houdini.

**Open Image Denoise on CUDA.** OIDN runs on the CPU. GPU denoising uses OptiX.

**render_profile_viewer** runs on a Python 3 the user provides, with PySide6, numpy and
OpenImageIO. The other Python tools run on the bundled Python.
