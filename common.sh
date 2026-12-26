# Shared settings of the build scripts (sourced; Linux, WSL or GitHub Actions).
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# The PrusaSlicer release this port builds: a tag of github.com/prusa3d/PrusaSlicer
UPSTREAM_TAG="$(tr -d '\r\n ' < "$HERE/upstream-version.txt")"
SRC=/work/PrusaSlicer-android
PORT=/work/android-port
NDK=/opt/android-ndk-r27c
API=29
JOBS=${JOBS:-$(nproc)}
ABI=${1:-x86_64}
case "$ABI" in
  x86_64)    TRIPLE=x86_64-linux-android;  DEPS_BUILD=deps/build;           APP_BUILD=build-android ;;
  arm64-v8a) TRIPLE=aarch64-linux-android; DEPS_BUILD=deps/build-arm64-v8a; APP_BUILD=build-android-arm64-v8a ;;
  *) echo "unknown ABI $ABI"; exit 1 ;;
esac
export LC_ALL=C.UTF-8
