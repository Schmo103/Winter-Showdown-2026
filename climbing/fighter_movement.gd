class_name FighterMovement
extends PlatformerMovement
## How a [FighterController] moves: everything the addon's movement has, plus the ground slide
## and faster dodges.

@export_group("Speed")
## Time to ease down from a run to a walk when only run is let go of.
@export_range(0.0, 2.0, 0.01, "suffix:s") var slow_down_time: float = 0.18
## How fast a fighter walks backward away from an opponent in front of them, compared to a usual walk.
@export_range(0.1, 1.0, 0.05) var back_speed: float = 0.35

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

@export_group("Wings")
## How high a fighter with wings jumps and how far they dash, compared to others. They cannot fly.
@export_range(0.5, 3.0, 0.05) var wing_jump: float = 1.3
@export_range(0.5, 3.0, 0.05) var wing_dash: float = 1.4
## Dashes that they have in the air before they must land.
@export_range(0, 10, 1) var wing_air_dashes: int = 2
## How much sooner they get to their speed, stop and turn around in the air.
@export_range(0.5, 5.0, 0.05) var wing_control: float = 1.8

## True while a slide still carries the body. [FighterController] sets it just for its own step.
var is_coasting: bool = false
## From 1 for a fresh fighter to 0 for a tired one, who only walks, at [member tired_walk] of the
## usual speed. [FighterController] sets both just for its own step.
var vigor: float = 1.0
var tired_walk: float = 1.0
## Share of the speed that is lost to the weight of armor, and whether the fighter has wings.
## [FighterController] sets both just for its own step.
var burden: float = 0.0
var has_wings: bool = false
## True while the fighter walks backward away from an opponent. [FighterController] sets it too.
var is_retreating: bool = false
## Speed at which a blow carries the body along the ground, or 0. [FighterController] sets it too.
var carried: float = 0.0


func next_speed(
	speed: float, input: float, running: bool, on_floor: bool, at_apex: bool, delta: float
) -> float:
	if carried != 0.0 and on_floor:
		return carried
	var fresh_walk: float = walk_speed
	var fresh_run: float = run_speed
	walk_speed = fresh_walk * lerpf(tired_walk, 1.0, vigor)
	run_speed = lerpf(fresh_walk * tired_walk, fresh_run, vigor)
	walk_speed *= (1.0 - burden) * (back_speed if is_retreating and on_floor else 1.0)
	run_speed *= 1.0 - burden
	var step: float = delta * wing_control if has_wings and not on_floor else delta
	var next: float = super(speed, input, running, on_floor, at_apex, step)
	walk_speed = fresh_walk
	run_speed = fresh_run
	if on_floor and input * speed > 0.0 and absf(next) < absf(speed):
		var rate: float = (fresh_run - fresh_walk) / maxf(slow_down_time, 0.001)
		next = move_toward(speed, next, rate * delta)
	if is_coasting and input * speed >= 0.0 and absf(next) < absf(speed):
		return move_toward(speed, next, slide_friction * delta)
	return next
