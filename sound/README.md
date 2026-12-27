# Sound

Every sound of the game is in `sounds.pack`, one locked file that `SoundBank` opens. They come from the Sonniss GameAudioGDC bundles. Their license lets anyone use them in a game, without naming them, but not pass them on as sound files, also not after editing. This repository is public, so **never put single sound files in it**, and don't unpack this one for others.

owen chose every sound by ear. Nothing goes in before owen has said yes to it.

## In time with the picture

This matters most. Nothing here counts seconds from the start of an animation:

- **What hits** starts in the very tick in which the blow lands, the foot comes down or the body stops falling. The clips are cut so that their hit is at the start.
- **What rises**, such as the swing of a sword, is loudest somewhere in the middle. The pack knows where (`Clip.at`). In every tick the time that is left until the blow lands is asked from its animation, and the swing starts just that much before. If the blow is stopped, the swing fades.
- **Finishers** have a score, `finisher_score.gd`, that names the cue each sound belongs to. If a finisher is drawn differently, or slower, its sounds go along.

So a changed animation needs no changes here. A new finisher sounds like its weapon until it is in the score.

A normal player node turns every sound up over its first 12 ms, which takes the edge off blows. `Sounds` plays them all through a few players that run all the time, which does not have that.

## Who does what

| File | What it does |
| --- | --- |
| `sounds.gd` | The autoload `SoundRoom`. Plays clips, left or right of the middle and quieter further away, keeps the volume, and hangs the listeners below on whatever enters the tree |
| `sound_bank.gd` | Opens the pack and picks a clip, never the same one twice in a row. Menus always play the same one, listed in `ALWAYS` |
| `sound_levels.gd` | How loud each sound is. **Turn things up or down here** |
| `fighter_sounds.gd` | Swings, blows, blocks, armor, voices, steps, jumps, rolls, falls, climbing and wings of one fighter |
| `dragon_sounds.gd`, `sudden_death_sounds.gd` | Dragons, and skeletons that climb out of the ground. The body of a skeleton is heard like any fighter, only that it is made of bones |
| `finisher_sounds.gd`, `finisher_score.gd` | Finishers |
| `landing_sounds.gd` | Bodies of the dead and loose pieces that hit the ground |
| `ground.gd` | What is snow and what is stone. The hard bodies of a map are listed by name |
| `map_sounds.gd` | Wind, fire, bell, ravens, far away ice, the dragon's bones, dripping blood. A new map needs a line in `WINDS` |
| `mode_sounds.gd`, `buff_sounds.gd` | Rounds, waves, the join screen and the choice of a buff |
| `menu_sounds.gd` | Every button of every menu, without adding anything to them |

With the blood turned off, nothing wet is heard.

The export presets name `sound/sounds.pack` in their `include_filter`, otherwise an exported game is silent.
