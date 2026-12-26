#!/bin/bash
# Cross-compiles PrusaSlicer's dependencies for Android with the NDK.
# Usage: [JOBS=n] build-deps.sh [x86_64|arm64-v8a]
set -euo pipefail
source "$(dirname "$0")/common.sh"
# only one build at a time
exec 9>/tmp/ps-android-deps.lock
flock 9
echo "ABI=$ABI JOBS=$JOBS $UPSTREAM_TAG"
bash "$HERE/fetch-source.sh" "$ABI"
cd "$SRC"
bash "$HERE/apply-patches-deps.sh" "$SRC"

# autotools deps (GMP, MPFR, OpenSSL) pick the compiler from the environment
TC="$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin"
export CC="$TC/$TRIPLE$API-clang" CXX="$TC/$TRIPLE$API-clang++"
export AR="$TC/llvm-ar" RANLIB="$TC/llvm-ranlib" STRIP="$TC/llvm-strip" NM="$TC/llvm-nm" LD="$TC/ld.lld"
export ANDROID_NDK_ROOT="$NDK" ANDROID_NDK_HOME="$NDK"
export PATH="$TC:$PATH"

# re-read recipes on every run (apply-patches-deps may have changed them)
if [ -f "$DEPS_BUILD/CMakeCache.txt" ]; then
  cmake "$DEPS_BUILD"
else
  cmake -S deps -B "$DEPS_BUILD" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_TOOLCHAIN_FILE="$HERE/android-$ABI.toolchain.cmake" \
    "-DPrusaSlicer_deps_PACKAGE_EXCLUDES=wxWidgets|sentry|GLEW|Catch2|Trumpeloeil"
fi
# Boost only exists after extraction: patch what the first attempt unpacked, then retry once
cmake --build "$DEPS_BUILD" -j"$JOBS" || {
  bash "$HERE/apply-patches-deps.sh" "$SRC"
  cmake --build "$DEPS_BUILD" -j"$JOBS"
}
echo DEPS_DONE
