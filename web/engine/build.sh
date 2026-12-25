#!/bin/bash
# Builds ../engine.zip, the Godot that runs in the browser. Needs git, python with scons, and about 15 minutes.
# Give the folder to work in, which should not be in the project: web/engine/build.sh /tmp/engine
set -e
here="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$1" && cd "$1"
[ -d emsdk ] || git clone --depth 1 https://github.com/emscripten-core/emsdk
emsdk/emsdk install 4.0.11 && emsdk/emsdk activate 4.0.11
source emsdk/emsdk_env.sh
if [ ! -d godot ]; then
	git clone --depth 1 -b 4.7-stable https://github.com/godotengine/godot
	git -C godot apply "$here/faster.patch"
fi
rm -rf modules && mkdir modules
cp -r "$here/quick_cloth" modules/
cp "$here"/../../native/src/quick_*.{cpp,h} modules/quick_cloth/
cd godot
options=$(sed -n 's/ = /=/;s/"//g;/^[a-z]/p' "$here/options.py")
scons $options custom_modules=../modules -j"$(nproc)"
cp bin/godot.web.template_release.wasm32.nothreads.zip "$here/../engine.zip"
