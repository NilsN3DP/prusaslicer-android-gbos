#!/bin/bash
# Android-specific adjustments of the dependency recipes, applied to the build copy (idempotent).
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
SRC=${1:-/work/PrusaSlicer-android}
cd "$SRC"
trap 'echo "apply-patches-deps.sh: line $LINENO failed: upstream changed, adapt this patch" >&2' ERR

# GMP: clang rejects the C-only -std=gnu11 in CXXFLAGS (gcc ignores it)
if ! grep -q _gmp_cxxflags deps/+GMP/GMP.cmake; then
  sed -i -e 's|"CXXFLAGS=${_gmp_ccflags}"|"CXXFLAGS=${_gmp_cxxflags}"|' \
    -e 's|^\( *\)set(_cfg_cmd env "CFLAGS|\1string(REGEX REPLACE "-std=[^ ]+" "" _gmp_cxxflags "${_gmp_ccflags}")\n&|' deps/+GMP/GMP.cmake
fi
grep -q '"CXXFLAGS=${_gmp_cxxflags}"' deps/+GMP/GMP.cmake
grep -q '_gmp_cxxflags "${_gmp_ccflags}"' deps/+GMP/GMP.cmake

# OpenSSL: has its own android-* targets (uses ANDROID_NDK_ROOT + clang from PATH), no cross prefix
if ! grep -q 'android-${ANDROID_ABI}\|_ossl_android' deps/+OpenSSL/OpenSSL.cmake; then
  perl -0pi -e 's/\nelseif \(CMAKE_CROSSCOMPILING\)\n/\nelseif (ANDROID)\n    set(_conf_cmd env -u CC -u CXX -u AR -u RANLIB -u NM -u LD ".\/Configure")\n    set(_cross_arch android-\${ANDROID_ABI} -D__ANDROID_API__=\${ANDROID_NATIVE_API_LEVEL})\nelseif (CMAKE_CROSSCOMPILING)\n/' deps/+OpenSSL/OpenSSL.cmake
fi
grep -q 'android-${ANDROID_ABI}\|_ossl_android' deps/+OpenSSL/OpenSSL.cmake
# OpenSSL names the arm targets android-arm64 / android-arm, not after the Android ABI
if ! grep -q '_ossl_android' deps/+OpenSSL/OpenSSL.cmake; then
  perl -0pi -e 's/(\n(\s*))set\(_cross_arch android-\$\{ANDROID_ABI\}/$1if (ANDROID_ABI STREQUAL "arm64-v8a")\n$2    set(_ossl_android android-arm64)\n$2elseif (ANDROID_ABI STREQUAL "armeabi-v7a")\n$2    set(_ossl_android android-arm)\n$2else ()\n$2    set(_ossl_android android-\${ANDROID_ABI})\n$2endif ()\n$2set(_cross_arch \${_ossl_android}/' deps/+OpenSSL/OpenSSL.cmake
fi
grep -q 'set(_cross_arch ${_ossl_android}' deps/+OpenSSL/OpenSSL.cmake
# arm64: OpenSSL 3.5's poly1305 SVE2 assembly is not position independent and breaks linking libmain.so
sed -i 's|set(_ossl_android android-arm64)$|set(_ossl_android android-arm64 no-asm) # android: arm64 no-asm|' deps/+OpenSSL/OpenSSL.cmake
grep -q 'android: arm64 no-asm' deps/+OpenSSL/OpenSSL.cmake

# PNG: Linux takes the system libpng; Android has none, so build it like on macOS / Windows
if ! grep -q 'MSVC OR APPLE OR EMSCRIPTEN OR ANDROID' deps/+PNG/PNG.cmake; then
  sed -i 's/^if (MSVC OR APPLE OR EMSCRIPTEN)$/if (MSVC OR APPLE OR EMSCRIPTEN OR ANDROID)/' deps/+PNG/PNG.cmake
fi
grep -q 'MSVC OR APPLE OR EMSCRIPTEN OR ANDROID' deps/+PNG/PNG.cmake

# Lua: built with plain make; the bare NDK clang lacks --target, so it compiled for the host (glibc)
if ! grep -q 'android: Lua' deps/+Lua/Lua.cmake; then
  perl -0pi -e 's/\n(\s*)if\(APPLE\)\n(\s*)set\(LUA_MAKE_TARGET "macosx"\)/\n$1if(ANDROID) # android: Lua\n$2set(LUA_MAKE_TARGET "posix")\n$2set(LUA_ENV "CC=\$ENV{CC}" "MYCFLAGS=-fPIC")\n$1elseif(APPLE)\n$2set(LUA_MAKE_TARGET "macosx")/' deps/+Lua/Lua.cmake
fi
grep -q 'android: Lua' deps/+Lua/Lua.cmake
# $ENV{CC} is whatever the configuring shell had: name the target's NDK clang wrapper explicitly
sed -i 's|"CC=$ENV{CC}"|"CC=${ANDROID_TOOLCHAIN_ROOT}/bin/${TOOLCHAIN_PREFIX}${ANDROID_NATIVE_API_LEVEL}-clang"|' deps/+Lua/Lua.cmake
grep -q 'TOOLCHAIN_PREFIX}${ANDROID_NATIVE_API_LEVEL}-clang' deps/+Lua/Lua.cmake

# curl: the settings of the Linux build (OpenSSL, no CA paths of the build host)
if ! grep -q 'MATCHES "Linux|Android"' deps/+CURL/CURL.cmake; then
  sed -i 's/^elseif(CMAKE_SYSTEM_NAME STREQUAL "Linux")/elseif(CMAKE_SYSTEM_NAME MATCHES "Linux|Android")/' deps/+CURL/CURL.cmake
fi
grep -q 'MATCHES "Linux|Android"' deps/+CURL/CURL.cmake

# Boost.Process: bionic has no <wordexp.h>; use the shim (patched into the extracted source)
for BOOST_SHELL in deps/build*/dep_Boost-prefix/src/dep_Boost/libs/process/src/shell.cpp; do
  if [ -f "$BOOST_SHELL" ] && ! grep -q android_wordexp.h "$BOOST_SHELL"; then
    cp "$HERE/shims/android_wordexp.h" "$(dirname "$BOOST_SHELL")/"
    sed -i 's|#include <wordexp.h>|#if defined(__ANDROID__)\n#include "android_wordexp.h"\n#else\n#include <wordexp.h>\n#endif|' "$BOOST_SHELL"
  fi
done
