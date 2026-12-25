# Quick cloth

The math of hanging cloth, sleeves and trousers, compiled, because it runs many times for every picture. The game uses it through `combat/quick_math.gd`, and the scripts do the same work where there is no library for the system, so nothing breaks without it.

After changing anything in `src/`, on a Linux computer (or WSL) with scons, g++ and g++-mingw-w64-x86-64:

    native/build.sh

That makes the files in `bin/` for Windows and Linux again. Then run `godot --headless --path . -s res://combat/tools/swift_cloth_test.gd`, which compares the library with the scripts and the addon. When a method gets other parameters or results, raise `version()` in `src/quick_cloth.cpp` and `VERSION` in `combat/quick_math.gd` together, so that an old library is left alone instead of misused.

For browsers the same code is part of the engine in `web/`, see its README.
