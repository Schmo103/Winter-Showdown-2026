#!/bin/bash
# Makes the version for Windows in windows/game. Needs Godot 4.7 for Linux or a Mac, as "godot" or in $GODOT, and
# its export templates.
set -e
cd "$(dirname "$0")/.."
godot="${GODOT:-godot}"
out="$PWD/windows/game"
copy="$(mktemp -d)"
trap 'rm -rf "$copy"' EXIT
tar cf - --exclude=.git --exclude=./.godot --exclude=./web --exclude=./windows/game . | tar xf - -C "$copy"
cp windows/preset.cfg "$copy/export_presets.cfg"

"$godot" --headless --path "$copy" --import > /dev/null 2>&1 || true
rm -rf "$out" && mkdir -p "$out"
"$godot" --headless --path "$copy" --export-release Windows "$out/Bloodrime.exe" > "$out/log.txt" 2>&1 || true
[ -s "$out/Bloodrime.exe" ] && [ -s "$out/Bloodrime.pck" ] && ls "$out"/*.dll > /dev/null || { cat "$out/log.txt"; exit 1; }
rm "$out/log.txt"
du -sh "$out"
