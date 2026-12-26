#!/bin/bash
# Copies the native libraries and PrusaSlicer's resources into the Gradle project.
# Runs after build-app.sh: its configure step adds the material database to the resources.
set -euo pipefail
source "$(dirname "$0")/common.sh"
LLVM=$NDK/toolchains/llvm/prebuilt/linux-x86_64
OUT="$HERE/app-project/jniLibs/$ABI"
mkdir -p "$OUT"
cp "$(find "$SRC/$APP_BUILD" -name libmain.so | head -1)" "$OUT/libmain.so"
cp "$SRC/$DEPS_BUILD/destdir/usr/local/lib/libSDL2.so" "$OUT/libSDL2.so"
cp "$LLVM/sysroot/usr/lib/$TRIPLE/libc++_shared.so" "$OUT/"
"$LLVM/bin/llvm-strip" --strip-unneeded "$OUT"/*.so
ls -la "$OUT"

# resources -> assets/resources (test data is only used by unit tests)
[ -f "$SRC/resources/matdb/matdb.zip" ] || { echo "resources/matdb is missing"; exit 1; }
mkdir -p "$HERE/app-project/assets"
rsync -a --delete --exclude test_data "$SRC/resources/" "$HERE/app-project/assets/resources/"
du -sh "$HERE/app-project/assets/resources"
