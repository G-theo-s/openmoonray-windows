# Lua ships a Makefile only. On Windows the library is a DLL (LUA_BUILD_AS_DLL), so every MoonRay
# DLL shares one Lua runtime, and the layout is the one CMake's FindLua expects with LUA_DIR.
# B045: see building/MAINTAINERS.md#b045.
cmake_minimum_required(VERSION 3.24)
project(lua C)

file(STRINGS src/lua.h _lua_major REGEX "^#define LUA_VERSION_MAJOR")
file(STRINGS src/lua.h _lua_minor REGEX "^#define LUA_VERSION_MINOR")
string(REGEX MATCH "[0-9]+" _lua_major "${_lua_major}")
string(REGEX MATCH "[0-9]+" _lua_minor "${_lua_minor}")

file(GLOB core_sources src/*.c)
list(REMOVE_ITEM core_sources ${CMAKE_CURRENT_SOURCE_DIR}/src/lua.c
     ${CMAKE_CURRENT_SOURCE_DIR}/src/luac.c
)
add_library(liblua SHARED ${core_sources})
target_compile_definitions(liblua PRIVATE LUA_BUILD_AS_DLL _CRT_SECURE_NO_WARNINGS)
set_target_properties(liblua PROPERTIES OUTPUT_NAME lua${_lua_major}${_lua_minor})

add_executable(lua src/lua.c)
target_link_libraries(lua PRIVATE liblua)

# luac uses Lua internals that the DLL does not export, so it compiles the core in.
add_executable(luac src/luac.c ${core_sources})
target_compile_definitions(luac PRIVATE _CRT_SECURE_NO_WARNINGS)

install(TARGETS liblua lua luac RUNTIME DESTINATION bin LIBRARY DESTINATION lib
        ARCHIVE DESTINATION lib
)
install(FILES src/lua.h src/luaconf.h src/lualib.h src/lauxlib.h src/lua.hpp DESTINATION include)
