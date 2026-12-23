class_name VirtualPad
extends RefCounted
## The buttons of one fighter, by the names of their input actions, and where the fighter aims.
##
## A fighter reads nothing else. [PlayerDevice] fills it in for someone at this computer and
## [Dummy] for itself, and for an online opponent it can be filled in from the network.

## Where the fighter aims, in world space, if [member has_aim] is true.
var aim: Vector2 = Vector2.ZERO
var has_aim: bool = false

var _now: Dictionary[StringName, float] = {}
var _before: Dictionary[StringName, float] = {}
var _taps: Dictionary[StringName, bool] = {}


## Lets go of everything. Call it once per physics tick, before pressing what is held in that tick.
func next() -> void:
	_before = _now
	_now = {}
	_taps = {}


func press(action: StringName, strength: float = 1.0) -> void:
	_now[action] = strength


## Presses [param action] anew, even if it was held a tick ago.
func tap(action: StringName) -> void:
	_now[action] = maxf(get_strength(action), 1.0)
	_taps[action] = true


func get_strength(action: StringName) -> float:
	return _now.get(action, 0.0)


func is_pressed(action: StringName) -> bool:
	return get_strength(action) > 0.0


func is_just_pressed(action: StringName) -> bool:
	return _taps.has(action) or is_pressed(action) and _before.get(action, 0.0) <= 0.0
