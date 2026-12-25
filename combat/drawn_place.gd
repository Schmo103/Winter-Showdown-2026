class_name DrawnPlace
extends RefCounted
## Where something is seen that moves in ticks. Between two of them it is drawn on its way from the last to
## the next, and whatever is meant to stay with it has to be there too.

var _node: Node2D
var _last: Vector2 = Vector2.ZERO
var _now: Vector2 = Vector2.ZERO


## Call this at the end of every tick.
func follow(node: Node2D) -> void:
	_last = _now
	_now = node.global_position if node != null else _now
	if node != _node:
		_last = _now
	_node = node


func find() -> Vector2:
	return _last.lerp(_now, Engine.get_physics_interpolation_fraction())
