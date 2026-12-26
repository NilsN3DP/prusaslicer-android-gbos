#!/bin/bash
# Runs a build step on the CI and turns its error lines into annotations, so that the cause of a
# failure is visible on the run's page without digging through the log.
# Usage: ci-run.sh <command> [arguments]
set -uo pipefail
log="$(mktemp)"
"$@" 2>&1 | tee "$log"
status=${PIPESTATUS[0]}
[ "$status" = 0 ] && exit 0
annotate() { # GitHub wants line breaks and percent signs escaped
  local text
  text="$(sed 's/%/%25/g; s/\r//g' | cut -c1-600 | head -c 30000 | awk '{printf "%s%%0A", $0}')"
  [ -n "$text" ] && echo "::error title=$1::$text"
}
grep -aE '(error|undefined symbol|undefined reference|FAILED|CMake Error|failed:|No rule|cannot )' -A3 "$log" |
  grep -av '^--$' | awk '!seen[$0]++' | head -150 | annotate "error lines"
tail -n 60 "$log" | annotate "end of the log"
exit "$status"
