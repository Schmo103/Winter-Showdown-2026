# Climbing

`ClimbControls` lets a fighter climb ladders, walls and ledges with the Character Designer's climbing animations. Put it beside the character, under a `FighterController`, which is the addon's platformer controller plus sprinting backward while no opponent is in front, wings that float, dropping through platforms and room for climbing. W and Up are not jump there.

- W, Up or stick up: climb the nearest ladder, wall or, in the air, ledge. A wall is grabbed from up to 60 px to either side of its edge (`wall_reach`), so also from in front of a tower, and the fighter moves over to it.
- Without W, the fighter walks, runs and jumps past ladders and towers.
- Tap W at a ledge in the air: hang from it, where the feet have room. W pulls up, S lets go. `ledge_reach` and `ledge_slack` say how close it has to be.
- Let go of W: hold still on a ladder, slide down a wall.
- S: climb down, also from the top of a ladder, up to 40 px to either side of it (`top_reach`). On any other one-way platform, drop through it.
- Space: jump off, the way the fighter steers. On a wall, away from it.
- Steering or jumping goes on as soon as the feet are over an edge.

`climb_rate`, `pull_rate` and `slide_rate` say how much faster than drawn the climbing, the pull-up over an edge and the wall slide play.

## Movement

Speeds, jump and slide are in a `FighterMovement` resource, the Movement of the fighter. The demo's is `single_player_demo/demo_movement.tres`. A slide starts at the fighter's speed times `slide_boost` and slows down by `slide_friction`. The fighter stays down until `slide_end_speed` while crouch is held, and a jump breaks it off with its speed. Letting go of run eases down to a walk over `slow_down_time`. Dashes and backsteps go `dodge_rate` times as far as drawn, and they and rolls keep the speed of a run. Backing away from an opponent goes at `back_speed`, so that nobody simply walks out of a swing.

Wings fly at `wing_speed` times the running speed sideways. Holding jump in the air hovers at the same height, which costs `hover` stamina every second (`StaminaRules`). Out of breath they glide down.

- Space and S together while running, in either order: slide. S alone still drops through a platform.
- S, a direction and Space together, in any order, without running: roll on the ground that way.

## Making something climbable

- **Ladder:** an `Area2D` in the group `ladder` with one rectangle, from the floor it stands on up to exactly the floor it leads to. Rungs are 16 px apart, counted from the bottom, and the ladder should be at least 112 px high.
- **Wall:** a body with an upright face at least 73 px high. With a flat top and room to stand, the fighter pulls up onto it. On physics layer 1 it blocks the way. On layer 2 (`climb_layers`) fighters walk in front of it, and it needs a one-way platform on layer 1 as its top.
- **Ledge:** the edge of any flat floor. One-way platforms are only caught in the air.

`climb_move.gd` is one climb as a single clip. `climb_clips.gd` fills it with pieces of the addon's clips. `climb_finder.gd` looks for things to climb.
