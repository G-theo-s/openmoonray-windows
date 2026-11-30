# Copyright 2026 theo-s | Gramoria
# SPDX-License-Identifier: Apache-2.0
# cmake -DLUA_EXE=<lua.exe> -DLUA_SCRIPT=<bin2cc.lua> -DBYTECODE=<file> -DOUTPUT_CC=<generated .cc> -P lua_bin2cc.cmake
# Windows replacement for "luac -o - ... | lua bin2cc.lua > out": a pipe/stdin in text mode corrupts
# Lua bytecode (CR/LF and 0x1A), so bin2cc reads the bytecode FILE in binary mode instead.
foreach(v LUA_EXE LUA_SCRIPT BYTECODE OUTPUT_CC)
    if(NOT DEFINED ${v})
        message(FATAL_ERROR "lua_bin2cc.cmake: -D${v}= is required")
    endif()
endforeach()
execute_process(
    COMMAND "${LUA_EXE}" -e "io.input(io.open([[${BYTECODE}]], 'rb'))" "${LUA_SCRIPT}"
    OUTPUT_FILE "${OUTPUT_CC}"
    RESULT_VARIABLE rc
    ERROR_VARIABLE err)
if(NOT rc EQUAL 0)
    message(FATAL_ERROR "lua_bin2cc.cmake: ${LUA_EXE} ${LUA_SCRIPT} failed (${rc}): ${err}")
endif()
