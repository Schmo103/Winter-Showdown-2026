# The look of the interface

Everything the players read is made of things from the world of the game: planks and slabs on chains,
torn banners, a sword as red as garnet that is health, a blade of ice that is stamina, a jaw
that loses a tooth for every enemy. Ice always means "this one": what is chosen freezes over.

The colors are frozen steel, garnet red, wood, stone and bone. No fire and no bright orange.

## Where things are

| | |
| --- | --- |
| `theme.tres` | What every button, field, slider, tab and window looks like. It is the theme of the project, so new screens get it by themselves. Label variations: `TitleLabel`, `FadedLabel`. Button variations: `SmallButton` for long lists, `TileButton` for pictures. |
| `ink.gd` | The colors and fonts, and drawing text and pictures at the right size. |
| `prompt_line.gd` | Text with keys and controller buttons in it: `[Space] jump   (A) jump`. |
| `menu_plank.gd`, `hung_slab.gd`, `hung_chains.gd`, `ice_crystals.gd` | Parts of the menus. Each plank of the main menu has its own picture, chosen with `piece`. Ice and frost grow by a second picture that says when each spot freezes. |
| `menu_scene.tscn` | The valley behind the main menu, in layers: sky, clouds, mountains and lake, mist, and the snow with the weapons, which has a second picture without blood (see `Gore`). |
| `planted_rib.gd` | The bones that hold up the main menu. They stand in the snow of the valley, further down in a high window. |
| `hud/` | Parts of the fight display. They are only drawn again when something changed. |
| `pictures/` | All pictures. They are twice as big as they are shown, to stay sharp on big screens. |
| `pieces/` | What most pictures are baked from, drawn like the parts of a character. |
| `fonts/` | Grenze and Grenze Gotisch, under the Open Font License. |

## Making the pictures again

```
godot --path . -s res://ui/tools/bake_ui.gd -- plank tile     baked from pieces/, needs a window
python ui/tools/paint_title.py                                the title
python ui/tools/paint_button.py                               the round buttons on phones, then paint_ui.py
python ui/tools/paint_logo.py                                 the icons of the game, after the main menu
python ui/tools/paint_splash.py                               what shows while the game starts
python ui/tools/paint_hud.py                                  the ice of the stamina, steel and skin
python ui/tools/paint_ice.py                                  the ice around who is ready and on the paused screen, and how it grows
python ui/tools/paint_planks.py                               the planks of the main menu and the ice on them
python ui/tools/paint_menu_scene.py                           the valley behind the main menu, and the snow at the ribs (a minute)
godot --path . -s res://ui/tools/bake_weapons.gd              the weapons in its snow, needs a window
python ui/tools/paint_ui.py                                   what is frozen over
godot --path . -s res://ui/tools/shoot_backdrop.gd            the mountains behind the menus
godot --headless --path . -s res://ui/tools/make_theme.gd     theme.tres and the fonts
```

The painting tools need numpy, scipy and pillow. `theme.tres` is written by its tool, so change the
tool and not the theme.

## Keeping it quick

`StillPicture.keep(control)` draws a control once into a picture and shows that picture until the control changes, instead of drawing all its parts in every frame. The figures on the plates and the help text use it. It is for things that seldom change; something that moves all the time gets slower by it.

`Detail` is the Graphics setting of the main menu. Below "best", `SmallScreen` draws everything with fewer lines and stretches it, fighters get `quick_ink.gdshader`, and the sky is drawn once. At "fastest", whatever is in the group `extra_detail` is hidden too. "Show speed" puts up the `SpeedDisplay`, which tells what the time of a picture goes to.
