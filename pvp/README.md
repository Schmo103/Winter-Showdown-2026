# Versus

Two to four players on one computer, everyone against everyone. `menu/main_menu.tscn` picks the mode, `menu/join_screen.tscn` the players and characters, and `duel.tscn` is the fight. `VersusSetup` carries the choices from one to the next. Run by itself, `duel.tscn` is a fight against the computer.

The join screen belongs to every mode. `VersusSetup` says which scene it starts (`arena`), how many players that takes and whether the computer can play; `choose_versus` and `choose_survival` set all of it. A `Seat` keeps its `number` when someone before it leaves, so take names and colors from there. "Create a character" opens the creator, and the player comes back to their seat with what they saved last. Tab or RB opens a `StatsSlab` with what the weapon and body of a character are like. `WeaponFacts` and `BodyFacts` in `combat/` work that out from the numbers and the drawing that a fight uses, so nothing has to be copied there when they change.

A round goes to the last one standing. Falling off the level counts as dying. If the last ones die in the same tick, nobody gets it. `MatchScore` counts: best of 5 goes to the first who has won 3. In endless mode it only keeps count. A round that goes on for too long turns into [sudden death](../sudden_death/README.md). Between rounds everyone is whole again, with full stamina and armor.

`duelist.tscn` is a fighter for a player. The computer's is `combat/dummy/dummy.tscn`. It fights whoever hit it, or the nearest (`Dummy.choose_opponent`). A new map needs a scene with `Spawns/Spawn1` and `Spawns/Spawn2` in place of `Map` in `duel.tscn`, and its size in `area` of the camera. More than two fighters start spread over the ground between -`SPREAD` and `SPREAD`, and swap places every round.

Fighters are on physics layer 3 and run into each other. They pass through each other while one rolls, slide down beside someone they land on, and walk over the dead (`FighterBody`).
