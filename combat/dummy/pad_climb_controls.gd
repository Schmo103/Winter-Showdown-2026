class_name PadClimbControls
extends ClimbControls
## Climbing for a fighter that presses its own buttons. Its body calls [method step] once those of
## the tick are pressed.


func _ready() -> void:
	super()
	set_physics_process(false)


func step(delta: float) -> void:
	_physics_process(delta)
