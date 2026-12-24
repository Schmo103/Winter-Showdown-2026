class_name ReachCursor
extends Node2D
## Shows at the mouse whether a blow would reach: a full dot where it lands, a ring where it is too
## far away. When the mouse itself is beside them, a small mark on the opponent shows where the blow
## would land, see [AutoRange]. Put one beside the fighter. Only for show.
##
## A player who aims with a stick, or keeps the mouse near the fighter, has no cursor on the screen, so
## the dot or ring is drawn where they aim. So it is for a computer fighter, whose dot is only there
## while it fights a player.
##
## Once a heavy attack has started, the dot goes to where that will land.

const NEAR: Texture2D = preload("res://ui/cursor_dot.png")
const FAR: Texture2D = preload("res://ui/cursor_far.png")
const HOTSPOT: Vector2 = Vector2(16.0, 16.0)
const MARK: Color = Color(1.0, 1.0, 1.0, 0.85)
const MARK_EDGE: Color = Color(0.05, 0.05, 0.08, 0.7)
const MARK_SIZE: float = 1.6
## The mark is not shown this close to the mouse.
const APART: float = 6.0

## In pixels of the window, however far away the camera is.
const DOT_SIZE: float = 6.5
const RING_SIZE: float = 8.5
const RING_WIDTH: float = 3.0
const EDGE: float = 2.5
## The marks at the feet of whom a player is locked on to, in pixels of the level: how far they are from
## the middle, how long and how thick.
const LOCK_WIDTH: float = 19.0
const LOCK_LENGTH: float = 7.0
const LOCK_THICKNESS: float = 2.0
const DOT_EDGE: Color = Color(0.02, 0.02, 0.05, 0.95)

@export var body: FighterBody
## Says whether the mouse aims. Without one it does.
@export var device: PlayerDevice
## The computer that aims, if it is no player.
@export var computer: Dummy
## The color of the dot and the ring that are drawn.
@export var tint: Color = Color(1.0, 0.86, 0.25)

var _is_near: bool = true
var _has_mark: bool = false
## True while the dot is drawn here, and is no cursor.
var _has_dot: bool = false
## The tick that this was last worked out for. The aim and the bodies only move in ticks.
var _tick: int = -1


func _ready() -> void:
	top_level = true
	z_index = 60


func _process(_delta: float) -> void:
	if Engine.get_physics_frames() == _tick:
		return
	_tick = Engine.get_physics_frames()
	_has_mark = false
	_has_dot = false
	queue_redraw()
	if computer != null and not computer.shows_aim():
		return
	if body.is_dead() or not body.character.motion.has_look_target:
		return
	var mouse: Vector2 = body.character.motion.look_target
	var place: Vector2 = mouse
	var is_near: bool = body.can_reach(mouse)
	if body.rules.auto_range:
		var target: FighterBody = AutoRange.find_target(body, mouse)
		mouse = AutoRange.snap(body, target, mouse, AutoRange.pick_zone(body, target, mouse))
		is_near = true
		if target != null:
			place = AutoRange.place_on(target, mouse, body.character.global_position.x, false)
			is_near = body.can_reach(place)
			_has_mark = is_near and place.distance_to(body.character.motion.look_target) > APART
			global_position = place
	if computer != null or device != null and not device.has_free_cursor():
		_has_dot = true
		_has_mark = false
		_is_near = is_near
		global_position = place
		if _shows_blow():
			_is_near = true
			global_position = body.get_aim()
		return
	if _shows_blow():
		# The cursor is where the mouse is, so the mark shows it.
		_has_mark = true
		global_position = body.get_aim()
	if is_near == _is_near:
		return
	_is_near = is_near
	Input.set_custom_mouse_cursor(NEAR if is_near else FAR, Input.CURSOR_ARROW, HOTSPOT)


## While a heavy attack goes to its target, that is what counts and not the mouse. For a computer
## fighter this is so for every blow.
func _shows_blow() -> bool:
	var clip: ActionClip = body.character.get_action()
	if clip == null or not clip.strikes() or body.character.aim_layer.aim_at == Vector2.INF:
		return false
	if computer == null and body.character.get_action_time() > clip.strike_to:
		return false
	return computer != null or AttackBook.is_heavy(body.rules.attacks.kind_of(clip))


func _draw() -> void:
	if computer == null and is_instance_valid(body.lock.target) and not body.is_dead():
		_draw_lock(body.lock.target)
	if _has_dot:
		_draw_dot(1.0 / get_canvas_transform().get_scale().x)
	if _has_mark:
		draw_circle(Vector2.ZERO, MARK_SIZE + 0.7, MARK_EDGE)
		draw_circle(Vector2.ZERO, MARK_SIZE, MARK)


func _draw_lock(target: FighterBody) -> void:
	var size: float = target.get_size()
	var feet: Vector2 = target.character.global_position - global_position
	for side: float in [-1.0, 1.0]:
		var corner: Vector2 = feet + Vector2(side * LOCK_WIDTH * size, 2.0)
		var line: PackedVector2Array = [
			corner - Vector2(0.0, LOCK_LENGTH), corner, corner - Vector2(side * LOCK_LENGTH, 0.0)
		]
		draw_polyline(line, DOT_EDGE, LOCK_THICKNESS + 1.6)
		draw_polyline(line, tint, LOCK_THICKNESS)


func _draw_dot(pixel: float) -> void:
	if _is_near:
		draw_circle(Vector2.ZERO, (DOT_SIZE + EDGE) * pixel, DOT_EDGE)
		draw_circle(Vector2.ZERO, DOT_SIZE * pixel, tint)
		draw_circle(Vector2.ZERO, DOT_SIZE * 0.4 * pixel, Color.WHITE)
		return
	var wide: float = (RING_WIDTH + EDGE * 2.0) * pixel
	draw_circle(Vector2.ZERO, RING_SIZE * pixel, DOT_EDGE, false, wide)
	draw_circle(Vector2.ZERO, RING_SIZE * pixel, tint, false, RING_WIDTH * pixel)


func _exit_tree() -> void:
	if computer != null or device != null and not device.has_free_cursor():
		return
	Input.set_custom_mouse_cursor(NEAR, Input.CURSOR_ARROW, HOTSPOT)
