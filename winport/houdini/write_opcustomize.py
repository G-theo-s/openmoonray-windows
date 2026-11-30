# Copyright 2026 theo-s | Gramoria
# SPDX-License-Identifier: Apache-2.0
"""hython: writes the MoonRay extras' OPcustomize, which hides upstream's shader node types that the generated
kit supersedes or that point at classes this MoonRay no longer has (old versions such as BaseMaterial /
LayerMap::2, stale HDAs such as NoiseMap). Hidden, not removed: scenes that use them still load.
usage: write_opcustomize.py <generated moonray_shaders.hda> <upstream otls dir> <out OPcustomize>"""
import glob
import os
import sys

import hou

generated_hda, upstream_dir, out_path = sys.argv[1:4]
generated = {d.nodeTypeName() for d in hou.hda.definitionsInFile(generated_hda)}
hide = set()
for path in glob.glob(os.path.join(upstream_dir, "Vop__DW_MOONRAY__*.hda")):
    for d in hou.hda.definitionsInFile(path):
        if d.nodeTypeCategory() == hou.vopNodeTypeCategory() and d.nodeTypeName() not in generated:
            hide.add(d.nodeTypeName())
with open(out_path, "w", newline="\n") as f:
    f.write("# MoonRay extras: upstream shader nodes superseded by the generated kit or stale (hidden, still loadable)\n")
    for name in sorted(hide):
        f.write("ophide Vop %s\n" % name)
print("hidden %d upstream shader types (generated kit: %d)" % (len(hide), len(generated)))
