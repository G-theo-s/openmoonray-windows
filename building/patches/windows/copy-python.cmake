# Copyright Contributors to the MoonRay Project
# SPDX-License-Identifier: Apache-2.0

# Copies a CPython installation without the packages installed into it, so that what the
# dependencies detect does not depend on them: Boost.Python builds its numpy library when it
# can import numpy. pip is installed again from the wheel CPython bundles; the marker that
# makes it refuse (PEP 668) describes the original installation, not this copy.
# Usage: cmake -DSOURCE=<python> -DDESTINATION=<copy> -P copy-python.cmake

file(REMOVE_RECURSE "${DESTINATION}/Lib/site-packages")
file(
    COPY "${SOURCE}/"
    DESTINATION "${DESTINATION}"
    PATTERN "site-packages" EXCLUDE
    PATTERN "EXTERNALLY-MANAGED" EXCLUDE
)
execute_process(
    COMMAND "${DESTINATION}/python.exe" -I -m ensurepip --default-pip
    OUTPUT_VARIABLE output
    ERROR_VARIABLE output
    RESULT_VARIABLE result
)
if(NOT result EQUAL 0)
    message(FATAL_ERROR "pip could not be installed into ${DESTINATION}:\n${output}")
endif()
