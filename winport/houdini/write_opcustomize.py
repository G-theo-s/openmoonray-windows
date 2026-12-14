# Copyright 2026 theo-s | Gramoria
# SPDX-License-Identifier: Apache-2.0
"""hython: sorts upstream's shader HDAs (copied into the installed otls dir) against the generated kit.
- Superseded (the generated kit defines the same node type): the upstream copy is deleted, so the kit's
  definition is the only one Houdini sees. Scenes that use the type load with the kit's node.
- Stale (types the kit does not define: old versions such as BaseMaterial / LayerMap::2, removed classes
  such as NoiseMap): kept and hidden in OPcustomize, so scenes that use them still load.
usage: write_opcustomize.py <generated moonray_shaders.hda> <installed otls dir> <out OPcustomize>"""
import glob
import os
import sys

import hou

generated_hda, otls_dir, out_path = sys.argv[1:4]
generated = {d.nodeTypeName() for d in hou.hda.definitionsInFile(generated_hda)}
hide = set()
superseded = []
for path in glob.glob(os.path.join(otls_dir, "Vop__DW_MOONRAY__*.hda")):
    names = [d.nodeTypeName() for d in hou.hda.definitionsInFile(path)
             if d.nodeTypeCategory() == hou.vopNodeTypeCategory()]
    if names and all(name in generated for name in names):
        superseded.append(path)
    else:
        hide.update(name for name in names if name not in generated)
for path in superseded:
    os.remove(path)
with open(out_path, "w", newline="\n") as f:
    f.write("# MoonRay extras: upstream shader nodes the generated kit does not define (hidden, still loadable)\n")
    for name in sorted(hide):
        f.write("ophide Vop %s\n" % name)
print("upstream shader types: %d superseded by the generated kit (removed), %d stale (hidden); generated kit: %d"
      % (len(superseded), len(hide), len(generated)))
