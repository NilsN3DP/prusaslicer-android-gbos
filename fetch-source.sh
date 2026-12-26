#!/bin/bash
# Downloads the PrusaSlicer release named in upstream-version.txt to /work/PrusaSlicer-android.
set -euo pipefail
source "$(dirname "$0")/common.sh"
STAMP="$SRC/.upstream-tag"
if [ -f "$SRC/CMakeLists.txt" ]; then
  have="$(cat "$STAMP" 2>/dev/null || echo unknown)"
  [ "$have" = "$UPSTREAM_TAG" ] && exit 0
  echo "$SRC holds $have, not $UPSTREAM_TAG: move it away first" >&2
  exit 1
fi
mkdir -p "$SRC"
curl -fsSL --retry 5 "https://github.com/prusa3d/PrusaSlicer/archive/refs/tags/$UPSTREAM_TAG.tar.gz" |
  tar xz --strip-components=1 -C "$SRC"
echo "$UPSTREAM_TAG" > "$STAMP"
echo "fetched $UPSTREAM_TAG"
