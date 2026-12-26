# Sudden death

A round of versus that goes on for longer than `sudden_death_after` of the `Duel` (45 seconds) turns into this: the red moon rises, skeletons climb out of the ground, and a dragon comes. They are against everyone, and they get more, stronger and cleverer until only one fighter is left. A new round starts by day again.

`SuddenDeath` builds everybody once, before the first round, because drawing a character takes too long in the middle of a fight. The duel calls `begin` when it is time, `stand_down` at the end of the round and `clear` before the next.

A stage lasts `STAGE_TIME`. What changes with it:

| | From the first stage | Later |
|---|---|---|
| Skeletons at once | 2 | 3 from the third stage, but 2 with more than two fighters |
| Who comes | risen | guards from the second stage, kings from the fourth |
| Skeletons after the same fighter | 1 | 2 from the fourth stage |
| Dragon | after 32 seconds | another 25 seconds after one falls |

## Skeletons

`SkeletonKind` has every number of how hard they are. They are enemies of `survival/` with their own body: `BoneCrowd` lets them get up near the fighters instead of walking in from the sides, they don't bleed (`FighterBody.bleeds`), and they fall apart when they die.

## Dragons

`Dragon` decides what one does, `DragonPosture` is how it holds itself, `DragonFlightLayer` bends its bones that way, and `DragonTurn` shows it from the front as it turns around. `sound/dragon_sounds.gd` is timed to these movements. `DragonBody` and `DragonCharacter` are the parts of a fighter that a dragon has too, so weapons hit it like anybody.

It circles, breathes fire or swoops, and after two to four attacks it lands to catch its breath, which is when it can be hit. Everything it does can be seen coming. Fire and claws can be blocked by facing them, with any guard, and rolled through. A parry against the claws brings it down for longer. From `SNAPS_FROM` on it bites whoever stands in front of it while it rests.

`Vector2` numbers in `Dragon` go from the clumsiest dragon to the cleverest (`wits`).

## Looks

The characters in `looks/` are drawn by the scripts in `tools/`, which take their pieces from the addon and from `characters/`. Running one writes its files again:

    godot --headless --path . -s sudden_death/tools/draw_skeletons.gd
    godot --headless --path . -s sudden_death/tools/draw_dragon.gd
