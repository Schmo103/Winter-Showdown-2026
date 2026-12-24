class_name MouseAim
extends StickAim
## Aims with the mouse in the same zone as the right stick: on the nearest opponent, or a little way
## ahead if nobody is there.
##
## Moving the mouse up and down goes from the head to the legs and stays there. A flick to the other
## side turns the fighter. Without one they turn by themselves, as with a stick.
##
## A player can choose the free mouse instead, see [method set_free]. That is remembered.

const SETTINGS: String = "user://controls.cfg"
const SECTION: String = "mouse"
const FREE: String = "is_free"
## How far the mouse goes from the head to the legs, in pixels of the screen, and how far to a side
## to turn the fighter.
const FULL_TRAVEL: float = 260.0
const TURN_TRAVEL: float = 70.0
## Moving to a side is forgotten this fast, so that only a flick turns, in pixels per second.
const TURN_FADE: float = 220.0
## How long a flick to a side where nobody stands holds, in seconds.
const HOLDS_FOR: float = 0.8

static var _is_free: bool = false
static var _is_loaded: bool = false

## From -1, the head, to 1, the legs.
var _height: float = 0.0
## The side the player chose with a flick, or 0.
var _held: float = 0.0
var _held_for: float = 0.0
## How far the mouse went toward the other side.
var _flick: float = 0.0


## Returns whether the player wants the mouse to go anywhere on the screen.
static func is_free() -> bool:
	if not _is_loaded:
		_is_loaded = true
		var file: ConfigFile = ConfigFile.new()
		if file.load(SETTINGS) == OK:
			_is_free = file.get_value(SECTION, FREE, false) == true
	return _is_free


static func set_free(on: bool) -> void:
	_is_loaded = true
	_is_free = on
	var file: ConfigFile = ConfigFile.new()
	file.load(SETTINGS)
	file.set_value(SECTION, FREE, on)
	var error: Error = file.save(SETTINGS)
	if error != OK:
		push_warning("Could not save %s: %s" % [SETTINGS, error_string(error)])


func face(side: float) -> void:
	super(side)
	_height = 0.0
	_held = 0.0
	_flick = 0.0


## Takes in that the mouse went [param way] pixels.
func move(way: Vector2) -> void:
	_height = clampf(_height + way.y / (FULL_TRAVEL * 0.5), -1.0, 1.0)
	_flick += way.x
	if _flick * _side <= 0.0 and absf(_flick) >= TURN_TRAVEL:
		_held = -_side
	elif _flick * _side >= TURN_TRAVEL:
		# Pushing on toward the side they face keeps them on it.
		_held = _side
	else:
		return
	_held_for = HOLDS_FOR
	_flick = 0.0


## Returns where [param fighter] aims now, in world space.
func step(fighter: FighterController, body: FighterBody, delta: float) -> Vector2:
	_flick = move_toward(_flick, 0.0, TURN_FADE * delta)
	_held_for -= delta
	var runs: bool = (
		fighter.pad.is_pressed(ControlLayout.RUN) and fighter.get_move_direction() != 0.0
	)
	if _held_for <= 0.0 and (runs or not _has_opponent(body, _held)):
		_held = 0.0
	var pushed: float = 0.0
	if _height != 0.0:
		pushed = signf(_height) * lerpf(SLACK, FULL_HEIGHT, absf(_height))
	var place: Vector2 = find(fighter, body, Vector2(_held, pushed))
	if body.lock.target != null:
		# A flick changes to someone else once.
		_held = 0.0
	return place


func _has_opponent(body: FighterBody, side: float) -> bool:
	var target: FighterBody = _find_opponent(body, side)
	return target != null and _is_on_side(body, target, side)
