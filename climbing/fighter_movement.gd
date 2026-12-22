class_name FighterMovement
extends PlatformerMovement
## How a [FighterController] moves: everything the addon's movement has, plus the ground slide,
## faster dodges and the roll in the air.

@export_group("Speed")
## Time to ease down from a run to a walk when only run is let go of.
@export_range(0.0, 2.0, 0.01, "suffix:s") var slow_down_time: float = 0.18

@export_group("Slide")
## Speed at the start of a slide, compared to the speed the fighter comes in with.
@export_range(0.5, 2.0, 0.05) var slide_boost: float = 1.2
## How fast a slide slows down. Lower slides further.
@export_range(0.0, 2000.0, 5.0, "suffix:px/s²") var slide_friction: float = 230.0
## The fighter stays down in the slide until it is slower than this, while crouch is held.
@export_range(0.0, 1000.0, 5.0, "suffix:px/s") var slide_end_speed: float = 130.0

@export_group("Dodges")
## How much further dashes and backsteps go than their animations were drawn. They and rolls
## also keep the speed of a run, slowing down like a slide.
@export_range(0.5, 4.0, 0.05) var dodge_rate: float = 1.0

@export_group("Air roll")
## How often a fighter can roll in the air before touching the ground or climbing again.
@export_range(0, 10, 1) var air_rolls: int = 1

## True while a slide still carries the body. [FighterController] sets it just for its own step.
var is_coasting: bool = false
## From 1 for a fresh fighter to 0 for a tired one, who only walks, at [member tired_walk] of the
## usual speed. [FighterController] sets both just for its own step.
var vigor: float = 1.0
var tired_walk: float = 1.0


func next_speed(
	speed: float, input: float, running: bool, on_floor: bool, at_apex: bool, delta: float
) -> float:
	var fresh_walk: float = walk_speed
	var fresh_run: float = run_speed
	walk_speed = fresh_walk * lerpf(tired_walk, 1.0, vigor)
	run_speed = lerpf(fresh_walk * tired_walk, fresh_run, vigor)
	var next: float = super(speed, input, running, on_floor, at_apex, delta)
	walk_speed = fresh_walk
	run_speed = fresh_run
	if on_floor and input * speed > 0.0 and absf(next) < absf(speed):
		var rate: float = (fresh_run - fresh_walk) / maxf(slow_down_time, 0.001)
		next = move_toward(speed, next, rate * delta)
	if is_coasting and input * speed >= 0.0 and absf(next) < absf(speed):
		return move_toward(speed, next, slide_friction * delta)
	return next
