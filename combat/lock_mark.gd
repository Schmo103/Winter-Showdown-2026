class_name LockMark
extends Node2D
## Two corners on the ground around the feet of whoever a player is locked on to. They stay under them
## without a tremble, and glide over when the player turns to someone else. Only for show.

## In pixels of the level: how far the corners are from the middle, how long and how thick they are.
const WIDTH: float = 19.0
const LENGTH: float = 7.0
const THICKNESS: float = 2.0
const EDGE: Color = Color(0.02, 0.02, 0.05, 0.95)
## How quickly the marks get to someone else, and how quickly they come and go.
const GLIDES: float = 13.0
const FADES: float = 11.0
## The marks come from this much further out.
const OPENS_FROM: float = 0.7

var tint: Color = Color.WHITE

var _target: FighterBody
## Whom the marks are for since the last tick.
var _next: FighterBody
var _feet: DrawnPlace = DrawnPlace.new()
## How far the marks still are from under the target.
var _off: Vector2 = Vector2.ZERO
var _size: float = 1.0
## How much of them there is, from 0 to 1.
var _shown: float = 0.0


func _ready() -> void:
	top_level = true
	# It goes along with what is drawn, not with the ticks.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## Call this at the end of every tick with whoever the player is locked on to, or null.
func tick(target: FighterBody) -> void:
	_feet.follow(target.character if target != null else null)
	_next = target


func _process(delta: float) -> void:
	var target: FighterBody = _next if is_instance_valid(_next) else null
	var share: float = 1.0 - exp(-FADES * delta)
	_shown = lerpf(_shown, 1.0 if target != null else 0.0, share)
	if target != null:
		var feet: Vector2 = _feet.find()
		if target != _target:
			_off = global_position - feet if _shown > 0.3 else Vector2.ZERO
			_size = _size if _shown > 0.3 else target.get_size()
		_off *= exp(-GLIDES * delta)
		_size = lerpf(_size, target.get_size(), 1.0 - exp(-GLIDES * delta))
		global_position = feet + _off
	_target = target
	visible = _shown > 0.02
	modulate.a = _shown
	queue_redraw()


func _draw() -> void:
	var way: float = WIDTH * _size * (1.0 + OPENS_FROM * (1.0 - _shown))
	for side: float in [-1.0, 1.0]:
		var corner: Vector2 = Vector2(side * way, 2.0)
		var line: PackedVector2Array = [
			corner - Vector2(0.0, LENGTH), corner, corner - Vector2(side * LENGTH, 0.0)
		]
		draw_polyline(line, EDGE, THICKNESS + 1.6)
		draw_polyline(line, tint, THICKNESS)
