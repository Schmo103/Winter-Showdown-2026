# Character creator

Open `character_creator.tscn` and press F6. Players make a character here and save it for the fights.

- **Surprise me** makes up a whole character. **Start from** takes one of the characters in `res://characters` as the start.
- **Parts** swaps heads, clothes, armor, weapons and shields. **Colors** changes each material. **Build** changes the proportions, but only a little: long arms and short legs win fights.
- Under the character is what counts in a fight: its weapon with both combos, its body and its armor. It is the `StatsSlab` of the join screen, laid out wide, and follows every change. **Stats** beside the moves, or X on a gamepad, hides it. Armor is read from what is drawn, see `combat/README.md`.
- On a gamepad, LB and RB turn the pages, A presses and B goes back. That needs A in `ui_accept` and B in `ui_cancel` in the Input Map, which Godot does not have by default.

## Saved characters

Each is a small text file in `user://characters` (on Windows `%APPDATA%\Godot\app_userdata\Winter Showdown 2026\characters`), so it also works in an exported game. The folder keeps the first name of the game on purpose (`custom_user_dir_name` in `project.godot`): changing it would leave everyone's characters and settings behind. The file holds what the player chose and not the drawing:

- the look it starts from,
- the kits that were swapped, by group and file name,
- the colors and the proportions.

The character is built from that each time it is loaded, so it follows changes to the kits and to the character it starts from. If a kit was renamed or removed, that part is left out. Nothing in the file can run code, so it is safe to send to another player.

```gdscript
for character_name: String in SavedCharacters.list():
	print(character_name)
damageable_character.definition = SavedCharacters.load_character("Red Wolf")
```

`load_character` returns null if the file can't be read, and a new copy each time.

## Adding more

Kits saved with **Save as kit** in the Character tab (`res://characters/kits/<group>/`) and characters saved in `res://characters` show up by themselves, if they are made for the Hero body.

## When the addon is updated

This uses scripts of its editor: `proportion_tool.gd`, `color_ramp.gd`, `character_mixer.gd` and `kit_library.gd`, and `kit_picture.gd` for the pictures. So don't leave `editor/` or `presets/kits/` out of an export, although the addon's README suggests that for a smaller one.
