class_name BackdropLayer
extends Node2D
## Scenery far behind the arena. It trails along with the camera, so that it seems far away.

## How far away it is: 0 is in the arena, 1 is so far that it never seems to move.
@export_range(0.0, 1.0, 0.01) var distance: float = 0.5
## Where the camera has to be for the layer to stand just as it does in the editor.
@export var seen_from: Vector2 = Vector2(0.0, -150.0)

@onready var _start: Vector2 = position


func _ready() -> void:
	# It is placed every drawn frame, which physics interpolation would fight.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _process(_delta: float) -> void:
	var camera: Camera2D = get_viewport().get_camera_2d()
	if camera != null:
		position = _start + (camera.get_screen_center_position() - seen_from) * distance
