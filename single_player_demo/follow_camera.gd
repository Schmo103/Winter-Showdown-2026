class_name FollowCamera
extends Camera2D
## Follows a character smoothly without leaving the arena.
##
## It moves once per drawn frame, before the backdrop does, so that the two never drift apart.

@export var target: Node2D
## Where it looks, seen from the feet of the target.
@export var offset_from_target: Vector2 = Vector2(0.0, -95.0)
## The middle of the view stays inside this area.
@export var bounds: Rect2 = Rect2(-550.0, -420.0, 1100.0, 330.0)
## How quickly it catches up. Higher is stiffer.
@export_range(0.5, 30.0, 0.5) var stiffness: float = 10.0

## Where the target stood in the last two physics steps.
var _last_feet: Vector2 = Vector2.ZERO
var _feet: Vector2 = Vector2.ZERO


func _ready() -> void:
	process_priority = -1
	# After the target has moved.
	process_physics_priority = 20
	if target != null:
		_feet = target.global_position
		_last_feet = _feet
		_look_at_place(_wanted_place())


func _physics_process(_delta: float) -> void:
	if target != null:
		_last_feet = _feet
		_feet = target.global_position


func _process(delta: float) -> void:
	if target != null:
		var share: float = 1.0 - exp(-stiffness * delta)
		_look_at_place(global_position.lerp(_wanted_place(), share))


func _wanted_place() -> Vector2:
	# Between physics steps the target is drawn part of the way, so look there too.
	var feet: Vector2 = _last_feet.lerp(_feet, Engine.get_physics_interpolation_fraction())
	return (feet + offset_from_target).clamp(bounds.position, bounds.end)


func _look_at_place(place: Vector2) -> void:
	global_position = place
	force_update_scroll()
