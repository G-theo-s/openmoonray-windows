# B050: see building/MAINTAINERS.md#b050.
# Windows has no bison or flex host packages; MoonRay's AOV expression parser needs both.
# WinFlexBison is a prebuilt release; win_bison.exe needs its data directory beside it.

if(NOT WIN32)
    return()
endif()

ExternalProject_Add(
    winflexbison
    URL https://github.com/lexxmark/winflexbison/releases/download/v${WINFLEXBISON_VERSION}/win_flex_bison-${WINFLEXBISON_VERSION}.zip
    URL_HASH SHA256=${WINFLEXBISON_SHA256}
    DOWNLOAD_EXTRACT_TIMESTAMP ON
    DOWNLOAD_DIR ${MOONRAY_WORK_ROOT}/downloads
    SOURCE_DIR ${MOONRAY_WORK_ROOT}/src/${MOONRAY_PROFILE}/winflexbison
    STAMP_DIR ${CMAKE_BINARY_DIR}/stamp/winflexbison
    LOG_DIR ${MOONRAY_WORK_ROOT}/logs/${MOONRAY_PROFILE}
    LOG_DOWNLOAD ON
    LOG_INSTALL ON
    LOG_OUTPUT_ON_FAILURE ON
    CONFIGURE_COMMAND ""
    BUILD_COMMAND ""
    INSTALL_COMMAND ${CMAKE_COMMAND} -E copy_directory <SOURCE_DIR> ${MOONRAY_WINFLEXBISON_DIR}
)
