# Climbing

`ClimbControls` lets a fighter climb ladders, walls and ledges with the Character Designer's climbing animations. Put it beside the character, under a `FighterController`, which is the addon's platformer controller plus sprinting backward and room for climbing.

- W, Up or stick up: climb. Walls and ledges also need the fighter to steer toward them.
- In the air, steering into a wall catches it, or the ladder in front of it. A ladder in the open is caught with W.
- Let go of W: hold still on a ladder, slide down a wall.
- S: climb down, also from the top of a ladder.
- Space: jump off, the way the fighter steers. On a wall, away from it.
- Steering or jumping goes on as soon as the feet are over an edge.

`climb_rate`, `pull_rate` and `slide_rate` say how much faster than drawn the climbing, the pull-up over an edge and the wall slide play.

## Making something climbable

- **Ladder:** an `Area2D` in the group `ladder` with one rectangle, from the floor it stands on up to exactly the floor it leads to. Rungs are 16 px apart, counted from the bottom, and the ladder should be at least 112 px high.
- **Wall:** any solid body with an upright face at least 73 px high. With a flat top and room to stand, the fighter pulls up onto it.
- **Ledge:** the edge of any flat floor. One-way platforms are only caught in the air, with W held.

`climb_move.gd` is one climb as a single clip. `climb_clips.gd` fills it with pieces of the addon's clips. `climb_finder.gd` looks for things to climb.
