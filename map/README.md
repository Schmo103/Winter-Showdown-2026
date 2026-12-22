# Maps

`bell_gate/bell_gate.tscn` is a ruined bell gate on a snowy crag. Instance it, and it brings its own collision, spawn points, backdrop and snowfall. The floor is at y = 0, the side ledges at -150 and the arch at -300; ledges and arch can be jumped through from below. Everything solid is on physics layer 1.

It is drawn behind the fighters. The backdrop follows whichever `Camera2D` is current and has room for a zoom of 0.8 or closer in a 1280 x 720 view.

## Changing the art

Each file in `bell_gate/pieces` is a drawing made of Character Designer parts, in the addon's Heavy Ink shader. The game does not load them; it shows the pictures in `bell_gate/textures`. After changing a piece or its colors, make its picture again (this needs the addon and a window, not `--headless`):

    godot -s res://map/tools/bake.gd -- bell arch

`styles` holds Heavy Ink with its rounding widened for stonework, and a calmer one for the backdrop.
