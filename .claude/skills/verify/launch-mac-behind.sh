#!/bin/bash
# Launches a Mac build in a window behind the owner's apps and prints its pid.
# Quits it if it comes to the front within 10 seconds, as a fullscreen launch does.
# Usage: launch-mac-behind.sh <path to Citybuilder.app> [value flags] [-uiTest… flags]
set -euo pipefail

app="${1:?usage: launch-mac-behind.sh <path to Citybuilder.app> [flags]}"
shift

# The value must be a plist boolean: the game ignores the string "NO" and goes fullscreen.
open -g -n "$app" --args -Citybuilder.macLaunchFullscreen '<false/>' -ApplePersistenceIgnoreState YES "$@"

pid=""
for _ in $(seq 40); do
  [ -n "$pid" ] || pid=$(pgrep -n -f "$app/Contents/MacOS/Citybuilder" || true)
  front=$(lsappinfo info -only pid "$(lsappinfo front)" | sed -n 's/.*pid = \([0-9]*\).*/\1/p')
  if [ -n "$pid" ] && [ "$front" = "$pid" ]; then
    kill "$pid"
    echo "quit $pid: it came to the front" >&2
    exit 1
  fi
  sleep 0.25
done

[ -n "$pid" ] || { echo "the app did not start" >&2; exit 1; }
echo "$pid"
