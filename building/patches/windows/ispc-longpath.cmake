# Usage: cmake -DEXECUTABLE=<ispc.exe> -P ispc-longpath.cmake
# Embeds longpath.manifest so ispc.exe can open paths longer than 260 characters where
# Windows long paths are enabled. Safe to run more than once.
# B044: see building/MAINTAINERS.md#b044.

execute_process(
    COMMAND mt.exe -nologo -manifest "${CMAKE_CURRENT_LIST_DIR}/longpath.manifest"
            "-outputresource:${EXECUTABLE};1"
    COMMAND_ERROR_IS_FATAL ANY
)
