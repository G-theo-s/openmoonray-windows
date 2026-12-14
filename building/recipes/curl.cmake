# B019: see building/MAINTAINERS.md#b019 (macOS library alias and TLS selection).
# B014: see building/MAINTAINERS.md#b014 (disable optional host-linked features).

if(WIN32)
    # B045: see building/MAINTAINERS.md#b045 (CMake build with Windows' own TLS, Schannel).
    moonray_cmake_dep(
        curl
        URL https://curl.se/download/curl-${CURL_VERSION}.tar.gz
        SHA256 ${CURL_SHA256}
        CMAKE_ARGS
            -DCURL_USE_SCHANNEL=ON -DCURL_USE_OPENSSL=OFF -DBUILD_CURL_EXE=OFF -DBUILD_TESTING=OFF
            -DCURL_BROTLI=OFF -DCURL_ZSTD=OFF -DUSE_LIBIDN2=OFF -DCURL_USE_LIBPSL=OFF
            -DUSE_NGHTTP2=OFF -DCURL_USE_LIBSSH2=OFF -DCURL_DISABLE_LDAP=ON -DCURL_ZLIB=ON
            -DBUILD_STATIC_LIBS=OFF
        ARTIFACTS lib/libcurl.* include/curl/curl.h
    )
    return()
endif()

if(APPLE)
    set(_curl_tls --with-secure-transport)
    # MoonRay's FindLibcurl looks for libcurl.so.4, even on macOS.
    set(_curl_post ln -sf ${MOONRAY_PREFIX}/lib/libcurl.4.dylib ${MOONRAY_PREFIX}/lib/libcurl.so.4)
else()
    set(_curl_tls --with-openssl=${MOONRAY_PREFIX} "LDFLAGS=-Wl,-rpath,${MOONRAY_PREFIX}/lib")
    set(_curl_post "")
endif()

# Every --without-* below turns off an optional feature that would otherwise link a host library.
moonray_make_dep(
    curl
    URL https://curl.se/download/curl-${CURL_VERSION}.tar.gz
    SHA256 ${CURL_SHA256}
    DEPENDS openssl
    CONFIGURE_ARGS ${_curl_tls} --without-brotli --without-zstd --without-libidn2 --without-libpsl
                   --without-nghttp2 --without-libssh2 --disable-ldap
    POST_INSTALL ${_curl_post}
    ARTIFACTS lib/libcurl.* include/curl/curl.h
)
