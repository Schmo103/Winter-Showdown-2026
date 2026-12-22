# Turning around

`FighterCharacter` is the addon's `ProceduralCharacter2D` plus a `TurnLayer`. Use it wherever a fighter is shown. The addon still turns the character around on one frame, so controls and attacks are not held up and the body never gets thin. The layer then swings the arms, weapon and torso around from where they were, bends the knees a little and steps the feet over.

`duration`, `dip`, `step_height`, `lean` and `weapon_tilt` on the character's Turn Layer change how it looks. Clear Turn Layer to turn around at once. It is added while the game runs, so nothing is changed in the addon or in the saved characters. It expects `MotionSet.turn_time` to be 0, the addon's default.

`FighterCharacter` also plays `rolling/roll.tres` and `rolling/air_roll.tres` in place of the addon's roll. A character with its own roll keeps it, and clearing Ground Roll or Air Roll brings back the addon's.

`action_rates` on the character plays a move faster or slower than it was drawn, by the id of its clip. The kick plays at 1.7 times its speed.
