# Copyright 2026 theo-s | Gramoria
# SPDX-License-Identifier: Apache-2.0

# Run after project() in the MoonRay projects built here. The dependency install can hold its own USD
# headers (a build without Python support), and dependencies found there put that include folder ahead
# of USD's: the layer's headers, which match the libraries these projects run with, must come first.
include_directories(BEFORE "${CMAKE_INSTALL_PREFIX}/include")
