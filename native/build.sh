#!/bin/bash
# Builds the library for Windows and Linux on a Linux computer with scons, g++ and g++-mingw-w64-x86-64.
set -e
cd "$(dirname "$0")"
[ -d godot-cpp ] || git clone --depth 1 -b godot-4.5-stable https://github.com/godotengine/godot-cpp
touch godot-cpp/.gdignore
for platform in linux windows; do
	scons platform=$platform arch=x86_64 target=template_release use_mingw=yes -j"$(nproc)"
done
