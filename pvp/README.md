# Versus

Two players on one computer. `menu/main_menu.tscn` picks the mode, `menu/join_screen.tscn` the players and characters, and `duel.tscn` is the fight. `VersusSetup` carries the choices from one to the next. Run by itself, `duel.tscn` is a fight against the computer.

A round ends when a fighter dies or falls off the level. If both do so in the same tick, nobody gets it. `MatchScore` counts: best of 5 goes to the first who has won 3. In endless mode it only keeps count. Between rounds both are whole again, with full stamina and armor.

`duelist.tscn` is a fighter for a player. The computer's is `combat/dummy/dummy.tscn`. A new map needs a scene with `Spawns/Spawn1` and `Spawns/Spawn2` in place of `Map` in `duel.tscn`, and its size in `area` of the camera.

Fighters are on physics layer 3 and run into each other. They pass through each other while one rolls, slide down beside someone they land on, and walk over the dead (`FighterBody`).
