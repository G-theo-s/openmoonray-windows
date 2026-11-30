# Copyright 2026 theo-s | Gramoria
# SPDX-License-Identifier: Apache-2.0
# Lua ships a Makefile only; this builds liblua as a DLL (LUA_BUILD_AS_DLL) + installs the C headers
# and a LuaConfig-free layout that CMake's FindLua (LUA_DIR) understands: include/, lib/, bin/.
cmake_minimum_required(VERSION 3.23)
project(lua C)
file(GLOB core_src src/*.c)
list(REMOVE_ITEM core_src ${CMAKE_CURRENT_SOURCE_DIR}/src/lua.c ${CMAKE_CURRENT_SOURCE_DIR}/src/luac.c)
add_library(lua SHARED ${core_src})
target_compile_definitions(lua PRIVATE LUA_BUILD_AS_DLL _CRT_SECURE_NO_WARNINGS)
set_target_properties(lua PROPERTIES OUTPUT_NAME lua54)
add_executable(lua_exe src/lua.c)
target_link_libraries(lua_exe PRIVATE lua)
set_target_properties(lua_exe PROPERTIES OUTPUT_NAME lua)
# luac uses Lua internals that the DLL does not export, so it links the core sources statically.
add_executable(luac_exe src/luac.c ${core_src})
target_compile_definitions(luac_exe PRIVATE _CRT_SECURE_NO_WARNINGS)
set_target_properties(luac_exe PROPERTIES OUTPUT_NAME luac)
install(TARGETS lua lua_exe luac_exe RUNTIME DESTINATION bin LIBRARY DESTINATION lib ARCHIVE DESTINATION lib)
install(FILES src/lua.h src/luaconf.h src/lualib.h src/lauxlib.h src/lua.hpp DESTINATION include)
