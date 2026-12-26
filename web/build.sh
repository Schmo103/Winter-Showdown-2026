#!/bin/bash
# Makes the version for browsers in web/game. Needs Godot 4.7 for Linux or a Mac, as "godot" or in $GODOT.
set -e
cd "$(dirname "$0")/.."
godot="${GODOT:-godot}"
out="$PWD/web/game"
copy="$(mktemp -d)"
trap 'rm -rf "$copy"' EXIT
tar cf - --exclude=.git --exclude=./.godot --exclude=./web/game . | tar xf - -C "$copy"

# Pictures that stay compressed on the graphics card are 110 MB, too much to download. These are 5, and can't be
# told from the originals.
sed -i.old 's/^compress\/mode=2/compress\/mode=1/; s/^compress\/lossy_quality=.*/compress\/lossy_quality=0.95/' \
	$(grep -l '^compress/mode=2' -r "$copy" --include='*.import')

# The page. head.html and loading.html go into it.
python3 - "$copy" <<'PY'
import json, sys
copy = sys.argv[1]
preset = open(copy + "/web/preset.cfg").read()
preset = preset.replace("$ENGINE", copy + "/web/engine.zip").replace('"$HEAD"', json.dumps(open(copy + "/web/head.html").read() + open(copy + "/web/loading.html").read()))
open(copy + "/export_presets.cfg", "w").write(preset)
PY

"$godot" --headless --path "$copy" --import > /dev/null 2>&1 || true
rm -rf "$out" && mkdir -p "$out"
"$godot" --headless --path "$copy" --export-release Web "$out/index.html" > "$out/log.txt" 2>&1 || true
[ -s "$out/index.pck" ] && [ -s "$out/index.wasm" ] || { cat "$out/log.txt"; exit 1; }
rm "$out/log.txt"
mkdir "$out/loading"
cp web/loading/background.webp ui/pictures/blade_cold.png ui/pictures/blade_blood.png ui/pictures/hilt.png "$out/loading"
# The page shows this picture while it loads. Alone, because the sword under it is still filling up.
cp web/loading/logo.webp "$out/index.png"
du -sh "$out"
echo "To play it here: python3 -m http.server -d web/game 8000, then open http://localhost:8000"
