#!/bin/bash
# Compiles and links every OpenGL ES shader pair the way a strict driver (ANGLE) would.
set -euo pipefail
cd "$(dirname "$0")/app-project/assets/resources/shaders/ES"
bad=0 n=0
for vs in *.vs; do
  fs="${vs%.vs}.fs"
  [ -f "$fs" ] || continue
  n=$((n + 1))
  cp "$vs" /tmp/check.vert; cp "$fs" /tmp/check.frag
  if ! out="$(glslangValidator -l /tmp/check.vert /tmp/check.frag 2>&1)"; then
    echo "== ${vs%.vs}"; echo "$out" | grep -v '^/tmp'; bad=$((bad + 1))
  fi
done
echo "$n shader programs checked, $bad with errors"
[ "$bad" = 0 ]
