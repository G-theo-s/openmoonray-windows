# B011: see building/MAINTAINERS.md#b011 (pinned test-library source and artifacts).

if(WIN32)
    # B045: see building/MAINTAINERS.md#b045 (CMake build instead of autotools).
    moonray_cmake_dep(
        cppunit URL https://dev-www.libreoffice.org/src/cppunit-${CPPUNIT_VERSION}.tar.gz
        SHA256 ${CPPUNIT_SHA256}
        PATCH_SCRIPT ${MOONRAY_BUILDING_DIR}/patches/windows/cppunit.cmake
        ARTIFACTS lib/libcppunit.* include/cppunit/Test.h
    )
    return()
endif()

moonray_make_dep(
    cppunit URL https://dev-www.libreoffice.org/src/cppunit-${CPPUNIT_VERSION}.tar.gz
    SHA256 ${CPPUNIT_SHA256} ARTIFACTS lib/libcppunit.* include/cppunit/Test.h
)
