# Compiled code

The work that runs most often, compiled. The scripts do the same work where there is no library for the system, so nothing breaks without it.

- `quick_cloth` is the math of hanging cloth, sleeves and trousers. The game uses it through `combat/quick_math.gd`.
- `quick_motion` moves the bones of a fighter: breathing, walking, blows, legs on the ground, wings, chains. The game uses it through `combat/quick_animator.gd`. It copies the layers of the addon (`addons/character_designer`) and those in `combat/` step by step, so **a change to one of those layers has to be made here too**, and after an addon update they have to be compared again. Aim, guard, hits and a dead body's chain stay in the scripts and are called only when there is something for them to do.

To see whether something odd comes from here, set `QuickAnimator.is_on = false` before the fight starts: then the scripts move everyone.

After changing anything in `src/`, on a Linux computer (or WSL) with scons, g++ and g++-mingw-w64-x86-64:

    native/build.sh

That makes the files in `bin/` for Windows and Linux again. Then run `godot --headless --path . -s res://combat/tools/swift_cloth_test.gd`, which compares the library with the scripts and the addon. When a method gets other parameters or results, raise `version()` in its `.cpp` and `VERSION` in the script that uses it together, so that an old library is left alone instead of misused.

For browsers the same code is part of the engine in `web/`, see its README.
