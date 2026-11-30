# Copyright 2026 theo-s | Gramoria
# SPDX-License-Identifier: Apache-2.0
#
# Writes the Houdini package into PREFIX: MoonRay's shader nodes generated from this build's class
# descriptions, the Solaris nodes, the shelf and tabs, the shader translator, the usdMoonray schema and
# moonray.json. Run by the houdini_package target (cmake -P) with OMR_SOURCE, HFS, HOUDINI_BUILD,
# PYTHON_VERSION, MOONRAY_ROOT, PREFIX and WORK.

set(kitSrc "${OMR_SOURCE}/moonray/moonray_dcc_plugins/houdini")
set(kitDst "${PREFIX}/plugin/houdini")
set(hython "${HFS}/bin/hython.exe")
set(ENV{PATH} "${MOONRAY_ROOT}/bin;$ENV{PATH}")
file(MAKE_DIRECTORY "${WORK}" "${kitDst}/otls" "${kitDst}/soho/parameters" "${kitDst}/husdplugins/shadertranslators"
     "${kitDst}/toolbar" "${kitDst}/python${PYTHON_VERSION}libs" "${PREFIX}/bin")

function(run_hython log)
    # an installed MoonRay package would load the kit being replaced
    execute_process(COMMAND ${CMAKE_COMMAND} -E env HOUDINI_PACKAGE_SKIP=1 "${hython}" ${ARGN}
        OUTPUT_FILE "${WORK}/${log}.log" ERROR_FILE "${WORK}/${log}.err" RESULT_VARIABLE rc)
    if(NOT rc EQUAL 0)
        message(FATAL_ERROR "hython ${ARGV1} failed (${rc}), see ${WORK}/${log}.err")
    endif()
endfunction()

# upstream's shader nodes stay loadable for old scenes; the generated kit supersedes most of them
file(GLOB upstreamHdas "${kitSrc}/otls/Vop__DW_MOONRAY__*.hda")
file(COPY ${upstreamHdas} DESTINATION "${kitDst}/otls")

execute_process(COMMAND "${MOONRAY_ROOT}/bin/rdl2_json_exporter.exe" --dso_path "${MOONRAY_ROOT}/rdl2dso"
    --out "${WORK}/moonray_classes.json" RESULT_VARIABLE rc OUTPUT_QUIET)
if(NOT rc EQUAL 0)
    message(FATAL_ERROR "rdl2_json_exporter failed (${rc})")
endif()
run_hython(generate_kit "${kitSrc}/kit/generate_moonray_kit.py" --classes "${WORK}/moonray_classes.json"
    --template "${kitSrc}/otls/Vop__DW_MOONRAY__ConstantScalarMap__1.hda" --out "${WORK}/moonray_shaders.hda")
run_hython(generate_lops "${kitSrc}/kit/generate_moonray_lops.py" --classes "${WORK}/moonray_classes.json"
    --out "${WORK}/moonray_lops.hda")
# generated in the build folder: Houdini keeps a backup per library edit next to it; only the libraries ship
file(COPY "${WORK}/moonray_shaders.hda" "${WORK}/moonray_lops.hda" DESTINATION "${kitDst}/otls")
run_hython(opcustomize "${OMR_SOURCE}/winport/houdini/write_opcustomize.py" "${WORK}/moonray_shaders.hda"
    "${kitDst}/otls" "${kitDst}/OPcustomize")

file(GLOB pyModules "${kitSrc}/python/*.py")
file(COPY ${pyModules} DESTINATION "${kitDst}/python${PYTHON_VERSION}libs")
file(COPY "${kitSrc}/toolbar/moonray.shelf" DESTINATION "${kitDst}/toolbar")
file(COPY "${kitSrc}/husdplugins/shadertranslators/moonray.py" DESTINATION "${kitDst}/husdplugins/shadertranslators")

# Moonray tabs on LOPs: Houdini looks them up as soho/parameters/<renderer>_<group>.ds; upstream ships them
# for the out-of-process delegate only
file(GLOB dsFiles "${kitSrc}/soho/parameters/*.ds")
file(COPY ${dsFiles} DESTINATION "${kitDst}/soho/parameters")
foreach(group Aov Geometry Global Light)
    configure_file("${kitSrc}/soho/parameters/HdMoonrayRendererPlugin_${group}.ds"
        "${kitDst}/soho/parameters/HdMoonrayRendererDebugPlugin_${group}.ds" COPYONLY)
endforeach()

# usd_mipmap_images: converts a USD file's images to .tx; needs Python with pxr, so it runs on hython
configure_file("${OMR_SOURCE}/moonray/hydra/hdMoonray/cmd/usd_mipmap_images/usd_mipmap_images"
    "${PREFIX}/bin/usd_mipmap_images.py" COPYONLY)
file(RELATIVE_PATH coreBin "${PREFIX}/bin" "${MOONRAY_ROOT}/bin")
file(TO_NATIVE_PATH "${coreBin}" coreBin)
file(TO_NATIVE_PATH "${hython}" hythonNative)
file(WRITE "${PREFIX}/bin/usd_mipmap_images.cmd"
    "@echo off\r\n"
    "rem usd_mipmap_images: converts the images a USD file uses to tiled, mip-mapped .tx and rewrites\r\n"
    "rem the USD files to use them. See usd_mipmap_images --help.\r\n"
    "setlocal\r\n"
    "set \"PATH=%~dp0;%~dp0${coreBin};%PATH%\"\r\n"
    "\"${hythonNative}\" \"%~dp0usd_mipmap_images.py\" %*\r\n")

# the MoonrayLightFilter / MoonrayMeshLight prim types, generated with this Houdini's USD
run_hython(usd_schema "${OMR_SOURCE}/winport/houdini/usdMoonray/make_schema.py" "${PREFIX}/plugin/pxr/usdMoonray")

# the package file: two variables locate everything, so an installer only sets those
string(REGEX MATCH "^[0-9]+\\.[0-9]+" hver "${HOUDINI_BUILD}")
string(REGEX REPLACE "^([0-9]+)\\.([0-9]+)$" "\\1.\\2" hlow "${hver}")
string(REGEX REPLACE "^([0-9]+)\\.([0-9]+)$" "\\2" hminor "${hver}")
math(EXPR hnext "${hminor} + 1")
string(REGEX REPLACE "^([0-9]+)\\.[0-9]+$" "\\1.${hnext}" hhigh "${hver}")
file(WRITE "${PREFIX}/moonray.json" "{
    \"enable\": \"houdini_version >= '${hlow}' and houdini_version < '${hhigh}'\",
    \"env\": [
        { \"MOONRAY_ROOT\": \"${MOONRAY_ROOT}\" },
        { \"MOONRAY_HOUDINI\": \"${PREFIX}\" },
        { \"PATH\": { \"value\": [\"$MOONRAY_HOUDINI/bin\", \"$MOONRAY_ROOT/bin\"], \"method\": \"append\" } },
        { \"PXR_PLUGINPATH_NAME\": { \"value\": \"$MOONRAY_HOUDINI/plugin/pxr\", \"method\": \"append\" } },
        { \"RDL2_DSO_PATH\": \"$MOONRAY_ROOT/rdl2dso\" },
        { \"MOONRAY_CLASS_PATH\": \"$MOONRAY_ROOT/coredata\" },
        { \"ARRAS_SESSION_PATH\": \"$MOONRAY_HOUDINI/sessions\" }
    ],
    \"path\": \"$MOONRAY_HOUDINI/plugin/houdini\"
}
")
message(STATUS "Houdini package: ${PREFIX}/moonray.json")
