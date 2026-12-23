class_name FighterMovement
extends PlatformerMovement
## How a [FighterController] moves: everything the addon's movement has, plus the ground slide
## and faster dodges.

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

@export_group("Wings")
## Gravity on a fighter with wings, compared to others: while it rises, and while it falls.
@export var wing_gravity: Vector2 = Vector2(0.7, 0.35)
## Fastest fall with wings, unless down is held. Holding jump glides, which is slower still.
@export_range(1.0, 2000.0, 1.0, "suffix:px/s") var wing_fall_speed: float = 170.0
## How fast wings carry sideways in the air, compared to a run, and how much sooner they get to
## that speed, stop and turn around.
@export_range(0.5, 3.0, 0.05) var wing_speed: float = 1.15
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
	walk_speed *= 1.0 - burden
	run_speed *= 1.0 - burden
	var is_flying: bool = has_wings and not on_floor
	if is_flying:
		run_speed *= wing_speed
	# In the air wings are always as quick as a run.
	var step: float = delta * wing_control if is_flying else delta
	var next: float = super(speed, input, running or is_flying, on_floor, at_apex, step)
	walk_speed = fresh_walk
	run_speed = fresh_run
	if on_floor and input * speed > 0.0 and absf(next) < absf(speed):
		var rate: float = (fresh_run - fresh_walk) / maxf(slow_down_time, 0.001)
		next = move_toward(speed, next, rate * delta)
	if is_coasting and input * speed >= 0.0 and absf(next) < absf(speed):
		return move_toward(speed, next, slide_friction * delta)
	return next


func gravity_for(velocity_y: float, jump_held: bool, down_held: bool) -> float:
	var gravity: float = super(velocity_y, jump_held, down_held)
	if not has_wings or velocity_y > 0.0 and down_held:
		return gravity
	return gravity * (wing_gravity.x if velocity_y < 0.0 else wing_gravity.y)


func fall_speed_limit(down_held: bool) -> float:
	var limit: float = super(down_held)
	return minf(limit, wing_fall_speed) if has_wings and not down_held else limit
