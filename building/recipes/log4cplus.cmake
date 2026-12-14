# 2.0.5 already caps its thread pool at 4; the old MoonRay patch no longer applies.

string(REPLACE "." "_" _log4cplus_tag ${LOG4CPLUS_VERSION})

if(WIN32)
    # B045: see building/MAINTAINERS.md#b045 (CMake build; narrow-character API, plain name; C++17).
    # B051: see building/MAINTAINERS.md#b051 (a newer release: 2.0.x hangs every tool at exit).
    string(REPLACE "." "_" _log4cplus_tag ${LOG4CPLUS_VERSION_WINDOWS})
    moonray_cmake_dep(
        log4cplus
        URL https://github.com/log4cplus/log4cplus/releases/download/REL_${_log4cplus_tag}/log4cplus-${LOG4CPLUS_VERSION_WINDOWS}.tar.gz
        SHA256 ${LOG4CPLUS_SHA256_WINDOWS}
        CMAKE_ARGS -DLOG4CPLUS_BUILD_TESTING=OFF -DLOG4CPLUS_BUILD_LOGGINGSERVER=OFF -DWITH_UNIT_TESTS=OFF
                   -DUNICODE=OFF -DLOG4CPLUS_ENABLE_DECORATED_LIBRARY_NAME=OFF -DCMAKE_CXX_STANDARD=17
        ARTIFACTS lib/liblog4cplus*
    )
    return()
endif()

moonray_make_dep(
    log4cplus
    URL https://github.com/log4cplus/log4cplus/releases/download/REL_${_log4cplus_tag}/log4cplus-${LOG4CPLUS_VERSION}.tar.xz
    SHA256 ${LOG4CPLUS_SHA256}
    ARTIFACTS lib/liblog4cplus*
)
