#!/usr/bin/env bash
set -euo pipefail
version=4.6.1
release="$version-stable"
root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"
mkdir -p .tools "build/xdg-data/godot/export_templates/$version.stable"
touch build/.gdignore
template_dir="$root/build/xdg-data/godot/export_templates/$version.stable"
base="https://github.com/godotengine/godot-builds/releases/download/$release"
editor="Godot_v${release}_linux.x86_64.zip"
templates="Godot_v${release}_export_templates.tpz"
executable="${editor%.zip}"
if [[ ! -x ".tools/$executable" || ! -s "$template_dir/windows_release_x86_64.exe" ]]; then
  downloads="$(mktemp -d)"
  trap 'rm -rf "$downloads"' EXIT
  cd "$downloads"
  for file in SHA512-SUMS.txt "$editor" "$templates"; do
    curl --fail --silent --show-error --location --retry 3 -o "$file" "$base/$file"
  done
  for file in "$editor" "$templates"; do
    awk -v name="$file" '$2 == name || $2 == "*" name' SHA512-SUMS.txt | sha512sum --check -
  done
  unzip -o "$editor" -d "$root/.tools"
  unzip -jo "$templates" templates/windows_release_x86_64.exe -d "$template_dir"
fi
cd "$root"
ln -sfn "$executable" .tools/godot
.tools/godot --version
