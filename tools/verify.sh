#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export XDG_DATA_HOME="$PWD/build/xdg-data"
export XDG_CONFIG_HOME="$PWD/build/xdg-config"
export XDG_CACHE_HOME="$PWD/build/xdg-cache"
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME" build/logs
touch build/.gdignore

run() {
  local log="$1"
  shift
  timeout 120 .tools/godot --headless "$@" 2>&1 | tee "build/logs/$log.log"
  if grep -Eq '^(SCRIPT ERROR|ERROR):' "build/logs/$log.log"; then
    return 1
  fi
}

run import --editor --import --path .
run startup --path . --quit-after 30
run tests --path . --script res://scripts/tests/v01.gd
