class_name PadClimbControls
extends ClimbControls
## Climbing for a fighter that nobody plays: it listens to a [VirtualPad]. Its body calls
## [method step] once the buttons of the tick are pressed.

var pad: VirtualPad


func _ready() -> void:
	super()
	set_physics_process(false)


func step(delta: float) -> void:
	_physics_process(delta)


func _held(action: StringName) -> bool:
	return input_enabled and pad.is_pressed(action)


func _just_pressed(action: StringName) -> bool:
	return input_enabled and pad.is_just_pressed(action)
