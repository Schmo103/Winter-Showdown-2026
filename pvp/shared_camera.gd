class_name SharedCamera
extends Camera2D
## Keeps all fighters in view: close while they are near each other, further out when they part.
##
## Like [FollowCamera] it moves once per drawn frame, before the backdrop does.

## Room beside the outer fighters, and above and below them, in pixels.
const ROOM: Vector2 = Vector2(210.0, 130.0)
## How far around the fighters a guest makes the camera look, in pixels.
const GUEST_ROOM: Vector2 = Vector2(260.0, 120.0)
## How fast it turns to a guest and away again.
const GUEST_RATE: float = 2.0
## From the feet of a fighter to the middle of the body.
const MIDDLE: Vector2 = Vector2(0.0, -60.0)

@export var nearest_zoom: float = 2.0
@export var farthest_zoom: float = 0.88
## What there is to see of the level.
@export var area: Rect2 = Rect2(-870.0, -640.0, 1740.0, 740.0)
@export_range(0.5, 30.0, 0.5) var stiffness: float = 7.0
## Going out has to keep up with someone who runs, coming back in can take its time.
@export_range(0.5, 30.0, 0.5) var zoom_out_stiffness: float = 6.0
@export_range(0.5, 30.0, 0.5) var zoom_in_stiffness: float = 2.0

var targets: Array[Node2D] = []
## Someone who should be seen too, as long as that does not take the camera far away from the targets.
var guest: Node2D

## Where the targets stood in the last two physics steps.
var _last_feet: PackedVector2Array = []
var _feet: PackedVector2Array = []
## What the guest adds to each side of the space of the fighters: left, top, right, bottom.
var _guest_room: Vector4 = Vector4.ZERO


func _ready() -> void:
	process_priority = -1
	# After the targets have moved.
	process_physics_priority = 20


## Looks at the targets at once instead of moving there.
func snap() -> void:
	_read_feet()
	_last_feet = _feet
	_guest_room = Vector4.ZERO
	_look(1.0, 1.0)


func _physics_process(_delta: float) -> void:
	_last_feet = _feet
	_read_feet()


func _process(delta: float) -> void:
	if _feet.is_empty() or _last_feet.size() != _feet.size():
		return
	_make_room_for_guest(1.0 - exp(-GUEST_RATE * delta))
	var is_going_out: bool = _wanted_zoom(_find_box()) < zoom.x
	var zoom_rate: float = zoom_out_stiffness if is_going_out else zoom_in_stiffness
	_look(1.0 - exp(-stiffness * delta), 1.0 - exp(-zoom_rate * delta))


func _read_feet() -> void:
	_feet = PackedVector2Array()
	for target: Node2D in targets:
		# Someone who fell off the level is not followed down.
		_feet.append(target.global_position.clamp(area.position, area.end))


func _look(move_share: float, zoom_share: float) -> void:
	if _feet.is_empty():
		return
	var box: Rect2 = _find_box()
	zoom = Vector2.ONE * lerpf(zoom.x, _wanted_zoom(box), zoom_share)
	var half: Vector2 = get_viewport_rect().size * 0.5 / zoom.x
	var from: Vector2 = area.position + half
	var to: Vector2 = area.end - half
	var goal: Vector2 = box.get_center()
	goal.x = clampf(goal.x, from.x, to.x) if from.x < to.x else area.get_center().x
	# The ground stays at the bottom, even if that shows more of the sky than there should be.
	goal.y = minf(maxf(goal.y, from.y), to.y)
	global_position = global_position.lerp(goal, move_share)
	force_update_scroll()


func _wanted_zoom(box: Rect2) -> float:
	var room: Vector2 = get_viewport_rect().size / (box.size + ROOM * 2.0)
	return clampf(minf(room.x, room.y), farthest_zoom, nearest_zoom)


func _make_room_for_guest(share: float) -> void:
	var wanted: Vector4 = Vector4.ZERO
	if guest != null:
		var box: Rect2 = _find_fighters()
		var place: Vector2 = guest.global_position + MIDDLE
		wanted.x = clampf(box.position.x - place.x, 0.0, GUEST_ROOM.x)
		wanted.y = clampf(box.position.y - place.y, 0.0, GUEST_ROOM.y)
		wanted.z = clampf(place.x - box.end.x, 0.0, GUEST_ROOM.x)
	_guest_room = _guest_room.lerp(wanted, share)


## Returns the space that has to be in the picture.
func _find_box() -> Rect2:
	return _find_fighters().grow_individual(_guest_room.x, _guest_room.y, _guest_room.z, _guest_room.w)


## Returns the space the fighters take up as they are drawn now.
func _find_fighters() -> Rect2:
	var share: float = Engine.get_physics_interpolation_fraction()
	var box: Rect2 = Rect2(_last_feet[0].lerp(_feet[0], share) + MIDDLE, Vector2.ZERO)
	for index: int in range(1, _feet.size()):
		box = box.expand(_last_feet[index].lerp(_feet[index], share) + MIDDLE)
	return box
