# Copyright 2026 theo-s | Gramoria
# SPDX-License-Identifier: Apache-2.0
"""Runs a script with the standalone layer's pxr: run_on_layer.py <layer> <script> [arguments]"""
import os
import runpy
import sys

layer, script = sys.argv[1:3]
sys.path.insert(0, os.path.join(layer, "lib", "python"))
dll_directories = [os.add_dll_directory(os.path.join(layer, name)) for name in ("bin", "lib")]
dll_directories += [os.add_dll_directory(path) for path in os.environ.get("OMR_DLL_PATH", "").split(";") if path]
sys.argv = sys.argv[2:]
runpy.run_path(script, run_name="__main__")
