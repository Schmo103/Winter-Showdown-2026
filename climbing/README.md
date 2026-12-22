# Climbing

`ClimbControls` lets a fighter climb ladders, walls and ledges with the Character Designer's climbing animations. Put it beside the character, under a `PlatformerController2D`. It leaves ordinary movement to the controller.

- W, Up or stick up: climb. Walls and ledges also need the fighter to steer toward them.
- Let go: hold still on a ladder or ledge, slide down a wall.
- S: climb down, also from the top of a ladder.
- Space: leave. On a wall, kick off it.

`climb_speed` plays the climbing faster. 1 is as drawn, about 32 pixels per second on a ladder.

## Making something climbable

- **Ladder:** an `Area2D` in the group `ladder` with one rectangle, from the floor it stands on up to exactly the floor it leads to. Rungs are 16 px apart, counted from the bottom, and the ladder should be at least 112 px high.
- **Wall:** any solid body with an upright face at least 73 px high. With a flat top and room to stand, the fighter pulls up onto it.
- **Ledge:** the edge of any flat floor, one-way platforms included, grabbed in the air. The fighter hangs from edges about 96 px or more above its feet and pulls straight up onto lower ones.

`climb_clips.gd` cuts the addon's clips to the right number of steps. `climb_finder.gd` looks for things to climb.
