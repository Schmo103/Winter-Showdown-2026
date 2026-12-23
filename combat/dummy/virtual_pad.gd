class_name VirtualPad
extends RefCounted
## The buttons of a fighter that nobody plays. It has the same ones as the player, by the names of
## their input actions.

var _now: Dictionary[StringName, float] = {}
var _before: Dictionary[StringName, float] = {}


## Lets go of everything. Call it once per physics tick, before pressing what is held in that tick.
func next() -> void:
	_before = _now
	_now = {}


func press(action: StringName, strength: float = 1.0) -> void:
	_now[action] = strength


func get_strength(action: StringName) -> float:
	return _now.get(action, 0.0)


func is_pressed(action: StringName) -> bool:
	return get_strength(action) > 0.0


func is_just_pressed(action: StringName) -> bool:
	return is_pressed(action) and _before.get(action, 0.0) <= 0.0
