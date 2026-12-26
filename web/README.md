# Playing in a browser

    web/build.sh

makes the browser version in `web/game` (Linux or a Mac, with Godot 4.7 as `godot`). To play it on the same computer:

    python3 -m http.server -d web/game 8000

and open http://localhost:8000. To put it online, upload that folder to any site that serves files, such as GitHub Pages, or zip it for itch.io. It needs no special headers. The first visit downloads about 33 MB.

## What makes it quick

- `engine.zip` is Godot 4.7 built for the web by `engine/build.sh`. Godot's own web version is built to be small, this one to be fast, without 3D (`engine/options.py`). The math of `native/` is inside it, because browsers can't load libraries like Windows does.
- `engine/faster.patch` changes Godot itself, only for builds without threads. Functions and properties that scripts use are remembered instead of looked up in several tables every time, and pictures go straight to the screen instead of through one more copy.
- On phones and tablets there are buttons on the screen, see `controls/README.md`. Held upright, `head.html` asks to turn the device. The keyboard of the phone opens for the name of a character (`experimental_virtual_keyboard`).
- The bar of the browser: on phones and tablets with Android the first touch makes the game fullscreen, until the player turns that off in the settings. iPhones have no fullscreen for pages, only an icon on the Home Screen opens them without the bar, so there the main menu has a plank that explains it (`TouchScreen.needs_home_screen`). On iPads fullscreen is a setting, because a finger that moves down ends it. On itch.io the icon should be made from the page of the game: the address of the game itself changes with every upload.
- `loading.html` is how the page looks while it downloads the game: the logo, and the sword of the health bar as the progress. `ui/pictures/splash.png` follows it, also on Windows, and looks the same with a full sword.
- `head.html` keeps the picture at 1080 lines on phones and tablets, and at 1440 on other screens.
- Map pictures are sent as WebP, because compressed for the graphics card they would be 110 MB.

After changing `native/src`, run `web/engine/build.sh` too, or raise the version number so that the scripts do the work until then.

The page of `web/build.sh` is made from `preset.cfg`. Exporting from the editor works too, but uses Godot's own slower version.

## Exporting for anything

`editor/export/convert_text_resources_to_binary` in the project settings has to stay off. With it on, Godot 4.7 leaves the packed arrays of our own resources out of the exported game, without a word: weapons had no combos (`WeaponCombo.buttons`) and limbs the wrong strength (`CombatRules.limb_strengths`).
