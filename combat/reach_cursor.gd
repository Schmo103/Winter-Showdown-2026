class_name ReachCursor
extends Node
## Shows at the mouse how far the weapon of a fighter reaches: a full dot where a blow lands, a ring
## where it is too far away. Put one beside the fighter. Only for show.

const NEAR: Texture2D = preload("res://ui/cursor_dot.png")
const FAR: Texture2D = preload("res://ui/cursor_far.png")
const HOTSPOT: Vector2 = Vector2(8.0, 8.0)

@export var body: FighterBody

var _is_near: bool = true


func _process(_delta: float) -> void:
	if not body.character.motion.has_look_target:
		return
	var is_near: bool = body.can_reach(body.character.motion.look_target)
	if is_near == _is_near:
		return
	_is_near = is_near
	Input.set_custom_mouse_cursor(NEAR if is_near else FAR, Input.CURSOR_ARROW, HOTSPOT)


func _exit_tree() -> void:
	Input.set_custom_mouse_cursor(NEAR, Input.CURSOR_ARROW, HOTSPOT)
