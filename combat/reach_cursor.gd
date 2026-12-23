class_name ReachCursor
extends Node2D
## Shows at the mouse whether a blow would reach: a full dot where it lands, a ring where it is too
## far away. When the mouse itself is beside them, a small mark on the opponent shows where the blow
## would land, see [AutoRange]. Put one beside the fighter. Only for show.

const NEAR: Texture2D = preload("res://ui/cursor_dot.png")
const FAR: Texture2D = preload("res://ui/cursor_far.png")
const HOTSPOT: Vector2 = Vector2(8.0, 8.0)
const MARK: Color = Color(1.0, 1.0, 1.0, 0.85)
const MARK_EDGE: Color = Color(0.05, 0.05, 0.08, 0.7)
const MARK_SIZE: float = 1.6
## The mark is not shown this close to the mouse.
const APART: float = 6.0

@export var body: FighterBody

var _is_near: bool = true
var _has_mark: bool = false


func _ready() -> void:
	top_level = true
	z_index = 60


func _process(_delta: float) -> void:
	_has_mark = false
	queue_redraw()
	if body.is_dead() or not body.character.motion.has_look_target:
		return
	var mouse: Vector2 = body.character.motion.look_target
	var place: Vector2 = mouse
	var is_near: bool = body.can_reach(mouse)
	if body.rules.auto_range:
		var target: FighterBody = AutoRange.find_target(body, mouse)
		is_near = true
		if target != null:
			place = AutoRange.place_on(target, mouse, body.character.global_position.x, false)
			is_near = body.can_reach(place)
			_has_mark = is_near and place.distance_to(mouse) > APART
			global_position = place
	if is_near == _is_near:
		return
	_is_near = is_near
	Input.set_custom_mouse_cursor(NEAR if is_near else FAR, Input.CURSOR_ARROW, HOTSPOT)


func _draw() -> void:
	if _has_mark:
		draw_circle(Vector2.ZERO, MARK_SIZE + 0.7, MARK_EDGE)
		draw_circle(Vector2.ZERO, MARK_SIZE, MARK)


func _exit_tree() -> void:
	Input.set_custom_mouse_cursor(NEAR, Input.CURSOR_ARROW, HOTSPOT)
