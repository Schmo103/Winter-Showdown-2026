class_name FighterController
extends PlatformerController2D
## The addon's platformer controller with what this game adds: sprinting backward at full speed,
## and room for [ClimbControls] to move the body.

## Does the climbing, if there is any. [ClimbControls] fills it in.
var climbing: ClimbControls

var _is_moving: bool = false
var _forced_side: float = 0.0
var _forced_left: float = 0.0


func _physics_process(delta: float) -> void:
	_forced_left -= delta
	# The addon asks this to keep a body that backs away from running.
	_is_moving = true
	super(delta)
	_is_moving = false


func is_backing_away() -> bool:
	return not _is_moving and super()


## Steers to [param side] for [param seconds], whatever the player does. A jump off a wall gets
## away from it this way while the player still steers into it.
func force_direction(side: float, seconds: float) -> void:
	_forced_side = side
	_forced_left = seconds


func _axis() -> float:
	return _forced_side if _forced_left > 0.0 else super()


func _climb(delta: float) -> void:
	if climbing == null or not climbing.is_climbing():
		super(delta)
		return
	velocity = climbing.plan_velocity(delta)
	move_and_slide()
	_was_on_floor = is_on_floor()
