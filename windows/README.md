# The version for Windows

    windows/build.sh

makes it in `windows/game` (Linux or a Mac, with Godot 4.7 as `godot` and its export templates). Zip the folder to pass it on. All files in it have to stay together: the `.pck` is the game, and the `.dll` the quick cloth math of `native/`. It is not signed, so Windows warns about it the first time.

The main menu shows `config/version` from the project settings. Raise it before every build that goes to players, and make the browser version (`web/build.sh`) with the same number.

`icon.ico` is the logo in every size Windows asks for, painted by `ui/tools/paint_logo.py`. The `.exe` has it from `preset.cfg`, the window and the taskbar from `config/windows_native_icon` in the project settings.
