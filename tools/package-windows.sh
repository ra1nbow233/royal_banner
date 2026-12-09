#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export XDG_DATA_HOME="$PWD/build/xdg-data"
export XDG_CONFIG_HOME="$PWD/build/xdg-config"
export XDG_CACHE_HOME="$PWD/build/xdg-cache"
mkdir -p build/windows build/logs "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
touch build/.gdignore
engine="$PWD/.tools/godot"
stage="$PWD/build/windows"
version="$(sed -n 's/^config\/version="\([0-9.]\+\)"$/\1/p' project.godot)"
test -n "$version"
archive="$PWD/build/RoyalBanner-v$version-Windows-x64.zip"
rm -f "$stage/RoyalBanner.exe" "$stage/RoyalBanner.pck" "$archive"
.tools/godot --headless --path . --export-release "Windows x64" "$stage/RoyalBanner.exe" \
  2>&1 | tee build/logs/windows-export.log
if grep -Eq '^(SCRIPT ERROR|ERROR):' build/logs/windows-export.log; then
  exit 1
fi
test -s "$stage/RoyalBanner.exe"
test -s "$stage/RoyalBanner.pck"
(
  cd "$stage"
  timeout 30 "$engine" --headless --main-pack RoyalBanner.pck --quit-after 30
) 2>&1 | tee build/logs/packed-startup.log
if grep -Eq '^(SCRIPT ERROR|ERROR):' build/logs/packed-startup.log; then
  exit 1
fi
file "$stage/RoyalBanner.exe" | grep -E 'PE32\+.*x86-64'
cp "docs/PLAYTEST_V$version.md" "$stage/试玩说明.txt"
cp assets/font-license.txt "$stage/FONT-LICENSE.txt"
cp assets/godot-license.txt "$stage/GODOT-LICENSE.txt"
cp assets/godot-copyright.txt "$stage/GODOT-COPYRIGHT.txt"
printf 'Royal Banner V%s\nGodot %s\nCommit %s\n' "$version" \
  "$(.tools/godot --version)" "$(git rev-parse HEAD)" > "$stage/VERSION.txt"
(
  cd "$stage"
  zip -X "$archive" RoyalBanner.exe RoyalBanner.pck 试玩说明.txt VERSION.txt FONT-LICENSE.txt GODOT-LICENSE.txt GODOT-COPYRIGHT.txt
)
unzip -t "$archive"
sha256sum "$archive"
