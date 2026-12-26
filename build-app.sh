#!/bin/bash
# Cross-compiles PrusaSlicer (libmain.so) for Android, after build-deps.sh.
# Usage: [JOBS=n] build-app.sh [x86_64|arm64-v8a]
set -euo pipefail
source "$(dirname "$0")/common.sh"
exec 9>/tmp/ps-android-deps.lock
flock 9
echo "ABI=$ABI JOBS=$JOBS $UPSTREAM_TAG"
bash "$HERE/fetch-source.sh" "$ABI"
bash "$HERE/apply-patches.sh" "$SRC"
# the project path may contain spaces, which add_subdirectory does not survive
mkdir -p "$PORT"
rsync -a --delete "$HERE/slic3r-platform-sdl" "$HERE/slic3r-app-android" "$HERE/slic3r-shared-android" "$PORT/"

LAUNCHER=()
command -v ccache >/dev/null && LAUNCHER=(-DCMAKE_C_COMPILER_LAUNCHER=ccache -DCMAKE_CXX_COMPILER_LAUNCHER=ccache)
cd "$SRC"
if [ -f "$APP_BUILD/CMakeCache.txt" ]; then
  cmake "$APP_BUILD"
else
  cmake -S . -B "$APP_BUILD" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_TOOLCHAIN_FILE="$HERE/android-$ABI.toolchain.cmake" \
    -DCMAKE_PREFIX_PATH="$SRC/$DEPS_BUILD/destdir/usr/local" \
    -DSLIC3R_ANDROID_PORT_DIR="$PORT" \
    -DSLIC3R_STATIC=ON -DSLIC3R_PCH=OFF -DSLIC3R_RELEASE_DEBUG_SYMBOLS=OFF "${LAUNCHER[@]}"
fi
# -k 0: report every compile error of a run, not just the first
cmake --build "$APP_BUILD" --target main -j"$JOBS" -- -k 0
echo APP_DONE
