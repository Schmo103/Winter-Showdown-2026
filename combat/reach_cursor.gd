class_name ReachCursor
extends Node2D
## Shows where the next blow will land, right there on the opponent. Put one beside the fighter. Only for
## show.
##
## Before a blow it is where a light one would land, at the head, the torso or the legs, whichever the mouse
## picks: a whole ring with a dot if that reaches, a broken ring if they are too far away. From the moment a
## blow starts until it lands, it is where that one lands. A claw above or below shows a heavy one, which
## comes from there. While a combo can go on, it shows the blow that comes next in the same way.
##
## A free mouse has a cursor of its own, which only aims. For a computer fighter this is only there while it
## fights a player.

const NEAR: Texture2D = preload("res://ui/cursor_dot.png")
const FAR: Texture2D = preload("res://ui/cursor_far.png")
const HOTSPOT: Vector2 = Vector2(16.0, 16.0)
## The arrow of the menus, as in the project settings.
const POINTER: Texture2D = preload("res://ui/pointer.png")
const POINTER_HOTSPOT: Vector2 = Vector2(3.0, 2.0)
## In reach, out of reach and the claw, side by side.
const MARKS: Texture2D = preload("res://combat/effects/aim.png")
const FRAME: float = 192.0

enum Mark { NEAR, FAR, CLAW }

## How wide the ring is, in pixels of the window, however far away the camera is: before a blow, and for one
## that is on its way.
const SIZE: float = 38.0
const STRIKING_SIZE: float = 50.0
## The claw, compared to the ring, and how far from its middle it is.
const CLAW_SIZE: float = 0.62
const CLAW_AWAY: float = 0.66
## How fast the mark moves to a new place, as a share of the way in a second, and how near counts as there.
const FOLLOWS: float = 34.0
const JUMPS_FROM: float = 90.0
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
## The color of the mark.
@export var tint: Color = Color(1.0, 0.86, 0.25)

var _is_near: bool = true
var _is_shown: bool = false
## The kind of the blow that it is for.
var _kind: AttackBook.Kind = AttackBook.Kind.THRUST
var _is_striking: bool = false
## Whether the mouse has a cursor that shows if it is near, and which one that is.
var _cursor: Texture2D = null
## The tick that this was last worked out for. The aim and the bodies only move in ticks.
var _tick: int = -1


func _ready() -> void:
	top_level = true
	z_index = 60


## Returns where the mark is, in world space.
func get_place() -> Vector2:
	return global_position


func _process(_delta: float) -> void:
	if Engine.get_physics_frames() == _tick:
		return
	_tick = Engine.get_physics_frames()
	var was_shown: bool = _is_shown
	_is_shown = false
	queue_redraw()
	if computer != null and not computer.shows_aim():
		return
	if body.is_dead() or not body.character.motion.has_look_target:
		return
	var landing: FighterBody.Landing = body.find_landing()
	_is_shown = true
	_is_near = landing.is_near
	_kind = landing.kind
	_is_striking = landing.is_striking
	var step: float = FOLLOWS * get_physics_process_delta_time()
	var is_far: bool = global_position.distance_to(landing.place) > JUMPS_FROM
	if not was_shown or is_far or _is_striking:
		step = 1.0
	global_position = global_position.lerp(landing.place, minf(step, 1.0))
	if computer == null and (device == null or device.has_free_cursor()):
		_show_cursor(NEAR if _is_near else FAR)


func _show_cursor(cursor: Texture2D) -> void:
	if cursor != _cursor:
		_cursor = cursor
		Input.set_custom_mouse_cursor(cursor, Input.CURSOR_ARROW, HOTSPOT)


func _draw() -> void:
	if computer == null and is_instance_valid(body.lock.target) and not body.is_dead():
		_draw_lock(body.lock.target)
	if not _is_shown:
		return
	var pixel: float = 1.0 / get_canvas_transform().get_scale().x
	var size: float = (STRIKING_SIZE if _is_striking else SIZE) * pixel
	_draw_mark(Mark.NEAR if _is_near else Mark.FAR, Vector2.ZERO, size)
	if AttackBook.is_heavy(_kind):
		var from: float = -1.0 if _kind == AttackBook.Kind.OVERHEAD else 1.0
		_draw_mark(Mark.CLAW, Vector2(0.0, from * CLAW_AWAY * size), size * CLAW_SIZE, from > 0.0)


func _draw_mark(mark: Mark, place: Vector2, size: float, is_turned: bool = false) -> void:
	draw_set_transform(place, PI if is_turned else 0.0)
	draw_texture_rect_region(
		MARKS,
		Rect2(-size * 0.5, -size * 0.5, size, size),
		Rect2(mark * FRAME, 0.0, FRAME, FRAME),
		tint
	)
	draw_set_transform(Vector2.ZERO)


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


func _exit_tree() -> void:
	_show_pointer()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_show_pointer()


## Gives the mouse back to the menus.
func _show_pointer() -> void:
	if _cursor != null:
		_cursor = null
		Input.set_custom_mouse_cursor(POINTER, Input.CURSOR_ARROW, POINTER_HOTSPOT)
