#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export XDG_DATA_HOME="$PWD/build/xdg-data"
export XDG_CONFIG_HOME="$PWD/build/xdg-config"
export XDG_CACHE_HOME="$PWD/build/xdg-cache"
mkdir -p build/standalone build/logs "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
touch build/.gdignore
version="$(sed -n 's/^config\/version="\([0-9.]\+\)"$/\1/p' project.godot)"
test -n "$version"
exe="$PWD/build/standalone/RoyalBanner-v$version-Windows-x64.exe"
rm -f "$exe"
.tools/godot --headless --path . --export-release "Windows x64 Standalone" "$exe" \
  2>&1 | tee build/logs/windows-standalone.log
if grep -Eq '^(SCRIPT ERROR|ERROR):' build/logs/windows-standalone.log; then exit 1; fi
file "$exe" | grep -E 'PE32\+.*x86-64'
pack="$(mktemp -d)"
trap 'rm -rf "$pack"' EXIT
python3 - "$exe" "$pack/game.pck" <<'PY'
from pathlib import Path
import struct
import sys

exe = Path(sys.argv[1]).read_bytes()
pe, = struct.unpack_from("<I", exe, 0x3C)
assert exe[pe:pe + 4] == b"PE\0\0"
sections, = struct.unpack_from("<H", exe, pe + 6)
optional_size, = struct.unpack_from("<H", exe, pe + 20)
first_section = pe + 24 + optional_size
for section in range(first_section, first_section + sections * 40, 40):
    if exe[section:section + 8].rstrip(b"\0") == b"pck":
        size, offset = struct.unpack_from("<II", exe, section + 16)
        assert size > 8 and exe[offset:offset + 4] == b"GDPC"
        Path(sys.argv[2]).write_bytes(exe[offset:offset + size])
        break
else:
    raise SystemExit("Missing embedded Godot resource pack")
PY
engine="$PWD/.tools/godot"
(
  cd "$pack"
  timeout 30 "$engine" --headless --main-pack game.pck --quit-after 30
) 2>&1 | tee build/logs/packed-standalone-startup.log
if grep -Eq '^(SCRIPT ERROR|ERROR):' build/logs/packed-standalone-startup.log; then exit 1; fi
(cd build/standalone && sha256sum "$(basename "$exe")" > SHA256SUMS.txt)
