# CppUnit ships autotools and old Visual Studio projects. On Windows it is built as a static
# library (MoonRay's unit tests only) with the layout FindCppUnit expects.
# B045: see building/MAINTAINERS.md#b045.
cmake_minimum_required(VERSION 3.24)
project(cppunit CXX)

file(GLOB sources src/cppunit/*.cpp)
list(FILTER sources EXCLUDE REGEX
     "(DllMain|UnixDynamicLibraryManager|ShlDynamicLibraryManager|BeOsDynamicLibraryManager)\\.cpp$"
)
add_library(cppunit STATIC ${sources})
target_include_directories(cppunit PUBLIC include)
target_compile_definitions(cppunit PRIVATE _CRT_SECURE_NO_WARNINGS)

install(TARGETS cppunit ARCHIVE DESTINATION lib)
install(DIRECTORY include/cppunit DESTINATION include FILES_MATCHING PATTERN "*.h")
