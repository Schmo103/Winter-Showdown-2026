class_name TouchAim
extends StickAim
## Aims with the thumb: how high is where it touched the sword or the shield, and the fighter turns by
## themselves.
##
## Whoever steers toward an opponent faces that one. Steering away from the only one there is walks backward.

## How far to a side the stick has to be for the fighter to look for an opponent there.
const LOOKS_FROM: float = 0.5

## From -1, the head, to 1, the legs.
var height: float = 0.0


## Returns where [param fighter] aims now, in world space.
func step(fighter: FighterController, body: FighterBody) -> Vector2:
	var side: float = 0.0
	var steering: float = fighter.get_move_direction()
	if absf(steering) >= LOOKS_FROM and has_opponent(body, signf(steering)):
		side = signf(steering)
	return find(fighter, body, Vector2(side, height))
