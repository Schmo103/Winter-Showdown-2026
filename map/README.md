# Maps

`bell_gate/bell_gate.tscn` is a ruined bell gate on a snowy crag. Instance it, and it brings its own collision, spawn points, backdrop and snowfall. The floor is at y = 0, the side ledges at -80 and the arch at -160, for fighters that jump 95 high; ledges and arch can be jumped through from below. Everything fighters stand on is on physics layer 1.

At the ends stand two towers for climbing. Fighters walk in front of them: their walls are on physics layer 2, which only climbing looks at, and their tops are one-way platforms on layer 1. The right one is 176 high. The left one is 208 high with a step at 128. Outside them the floor goes on to x = -700 and 700.

Ladders are `Area2D`s in the group `ladder`, under `Ladders`. Each area reaches from the foot of its ladder to the surface it leads to. The pictures, `ladder_gate` and `ladder_tower`, are seen a little from the side, with rungs 16 apart, like the addon's climbing clips, so ladder heights go in steps of 16.

It is drawn behind the fighters. The backdrop follows whichever `Camera2D` is current and has room for a zoom of 0.8 or closer in a 1280 x 720 view.

## Wyrm's Rest

`wyrms_rest/wyrms_rest.tscn` is a snowy pass with the bones of a dragon, made for up to four players against groups of enemies. It is about 2800 wide, twice the Bell Gate, with slopes up to 22 degrees, a broken step, a hollow and one pit with a bridge over it.

- `Spawns` has places for four players, `EnemySpawns` seven for enemies: caves at both ends, the doorways above them, and higher ground.
- `Area` is a `ReferenceRect` around what a camera should show. The backdrop has room for a zoom of 0.6.
- Each unbroken stretch of ground is one body with a `CollisionPolygon2D`. The cliffs at the ends lean back too far to climb.
- The standing stone can be climbed and walked past, like the towers and ladders of the Bell Gate.

Its pieces are made with `map/tools/bake_wyrms_rest.gd` and its land with `map/tools/paint_wyrms_rest.py`, which work like the tools below. The rock is painted to fit the collision, so after moving ground change `GROUND` in the painting script as well. It borrows the sky, wind, fire, pines and snow from `bell_gate`, so keep that folder.

## The night of the red moon

Some finishers turn day into night, see the act `shade` in `combat/finishers`. `red_moon/red_moon.gd` (`RedMoon`) does it on both maps: the moon burns through the sky, the night bursts out of it over the whole screen, and it is sucked back in when the finisher ends or is stopped. Whoever wants it calls `come` and later `go`; it is night while anyone does.

- It takes the place of the node set as `backdrop`, so by day it costs nothing. A new map needs one `RedMoon` right after its backdrop, set up like in the other two.
- The night is one shader over four pictures: sky, moon, clouds and land. It keeps its size on the screen however close the camera is. `python map/tools/paint_red_moon.py` paints them, with the valley of the main menu.
- Whatever has no material in the arena gets `night_paint.gdshader` for as long as it lasts. A shader of the arena has to include `night.gdshaderinc` and call `at_night`, like `flutter` and `swing`, and be in `RedMoon.KNOWING`. Fire, smoke and snow stay as they are.
- `COMES_IN` and `GOES_IN` are its times. The shape and colors of its edge are in `night.gdshaderinc`.

The rest of this page is about the Bell Gate.

## Backdrop

From back to front: the sky, two mountain ranges, a wooded valley, and dark cliffs with pines at the sides. Each is a `BackdropLayer`; its `distance` sets how much it trails the camera.

The sky is a shader, `bell_gate/sky.gdshader`. Its colors, sun, wind and cloud cover are settings on the material of `Backdrop/Sky/Air`.

The land, and the crag under the floor, are painted by a script, which needs numpy, scipy and pillow. Peaks, colors, snow, mist and trees are in its `LAYERS` and `CRAG` tables. Name the layers to repaint, or none for all:

    python map/tools/paint_mountains.py valley cliffs

The tall pines on the cliffs are sprites in `Backdrop/Cliffs`, so they can be moved by hand.

## Wind

Everything leans and swings with the gusts in `bell_gate/wind.gdshaderinc`, which blow to the left. The bell, clapper, banner and trees each have an amount to set on their material. The cloud, smoke and snow directions are set on their own. Each tall pine also has `along` (its x, for the gusts) and `phase` (how far out of step it sways) under Instance Shader Parameters, so give a copied pine its own.

## Foreground

Each file in `bell_gate/pieces` is a drawing made of Character Designer parts, in the addon's Heavy Ink shader. The game does not load them; it shows the pictures in `bell_gate/textures`. After changing a piece or its colors, make its picture again (this needs the addon and a window, not `--headless`):

    godot -s res://map/tools/bake.gd -- bell arch

The pines on the hills are pieces too: bake `pine_1` to `pine_4`, then repaint `valley`.

The fire basket burns with three small shaders, `fire`, `smoke` and `glow`, and an `Embers` particle node. Their colors, size and speed are settings on each material. `drawings_per_second` sets how choppy the fire looks.

Show the pictures at the size they were made, never scaled or stretched, or their lines and grain stop matching the rest. To resize something, change its piece and make its picture again. Stones are about 29 high, and rows are added from the bottom up, because each stone is shaded by the ones after it.

`styles` holds Heavy Ink with its rounding widened for stonework.

## Keeping it quick

Drawing layers over each other is what costs a weak graphics card the most, so the large pictures are not drawn where they are empty, or where something in front hides them. `cut_picture.gd` draws only the pieces that show. The pieces are found by a script, which needs numpy, scipy and pillow. Run it after painting, baking or moving anything on a map, or a part may be missing:

    python map/tools/cut_pictures.py

It knows how far the camera goes on each map (`MAPS` in the script). A camera that shows more than that gets the whole pictures.

The script also adds empty rows and columns to make the sides of some pictures multiples of 4. The large pictures are compressed on the graphics card (Compress > Mode: VRAM Compressed, High Quality in the Import dock), which needs that. They look the same, take a third of the memory and load faster. The first import after a change takes about a minute.

A sky without a picture stands still when the Graphics setting is not at its best. Snow, smoke, embers and firelight are in the group `extra_detail`, which is hidden at the lowest one.
