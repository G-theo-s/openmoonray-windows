# B014: see building/MAINTAINERS.md#b014 (no unused Python binding or tests).

set(_imath_post "")
if(WIN32)
    # B045: see building/MAINTAINERS.md#b045. Imath's exported targets add /EHsc to every
    # language; ISPC rejects it, so it is limited to C++.
    set(_imath_post ${CMAKE_COMMAND} -DFILE=${MOONRAY_PREFIX}/lib/cmake/Imath/ImathTargets.cmake -P
                    ${MOONRAY_BUILDING_DIR}/patches/windows/imath-ehsc.cmake
    )
endif()

moonray_cmake_dep(
    imath GIT_REPOSITORY https://github.com/AcademySoftwareFoundation/Imath.git
    GIT_TAG v${IMATH_VERSION} CMAKE_ARGS -DBUILD_TESTING=OFF -DPYTHON=OFF
    POST_INSTALL ${_imath_post}
    ARTIFACTS lib*/cmake/Imath/ImathConfig.cmake
)
