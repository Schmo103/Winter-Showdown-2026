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
## When the moment for the strong finisher of a weapon has come, see [ComboSituation], the blow that brings it glows
## above the mark. Only players see that.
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
## Those are for a phone or a tablet. Everywhere else, where the screen is much bigger, all of it is this much
## smaller.
const BIG_SCREEN_SHARE: float = 0.8
## The claw, compared to the ring, and how far from its middle it is.
const CLAW_SIZE: float = 0.72
const CLAW_AWAY: float = 0.86
## The heavy red band around the ring of a heavy blow, compared to the ring: how far out it is, how thick, and
## how much wider it starts, before it closes in.
const BAND_AWAY: float = 0.54
const BAND_WIDTH: float = 0.09
const BAND_EDGE: float = 0.05
const BAND_FROM: float = 0.9
const BIG_SCREEN_BAND_FROM: float = 0.4
const BAND_CLOSES: float = 9.0
const BAND: Color = Color(0.72, 0.13, 0.2)
const INK: Color = Color(0.02, 0.02, 0.05, 0.95)
## The picture of the blow that brings a strong finisher, compared to the ring: how big, how far above it, and the
## glow behind it.
const CHANCE_SIZE: float = 0.015
const CHANCE_AWAY: float = 1.35
const CHANCE_GLOW: float = 0.56
const CHANCE_COLOR: Color = Color(1.0, 0.74, 0.25)
const CHANCE_GROWS: float = 14.0
## How fast the mark moves to a new place, as a share of the way in a second, and how near counts as there.
const FOLLOWS: float = 34.0
const JUMPS_FROM: float = 90.0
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
## Whom the mark goes along with, where it belongs seen from their feet, and how far off that it still is.
var _under: DrawnPlace = DrawnPlace.new()
var _on: Node2D
var _spot: Vector2 = Vector2.ZERO
var _off: Vector2 = Vector2.ZERO
var _lock_mark: LockMark
## How far the band of a heavy blow still is from closed, from 1 to 0.
var _open: float = 0.0
## The blow that brings a strong finisher now, or -1, and how far its picture has grown.
var _chance: int = -1
var _grown: float = 0.0
var _share: float = 1.0 if TouchScreen.is_main() else BIG_SCREEN_SHARE
var _band_from: float = BAND_FROM if TouchScreen.is_main() else BIG_SCREEN_BAND_FROM
## Whether there was a tick since the place was looked for.
var _is_late: bool = true


func _ready() -> void:
	top_level = true
	z_index = 60
	# After everyone has moved.
	process_physics_priority = 100
	# It goes along with what is drawn, not with the ticks.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if computer == null:
		_lock_mark = LockMark.new()
		add_child(_lock_mark, false, Node.INTERNAL_MODE_BACK)


## Returns where the mark is, in world space.
func get_place() -> Vector2:
	return global_position


func _process(delta: float) -> void:
	# It is only looked at, so one search is enough when several ticks pass between two pictures.
	if _is_late:
		_is_late = false
		_find_place()
	_off *= exp(-FOLLOWS * delta)
	global_position = _under.find() + _spot + _off
	_open *= exp(-BAND_CLOSES * delta)
	_grown = lerpf(_grown, 0.0 if _chance < 0 else 1.0, 1.0 - exp(-CHANCE_GROWS * delta))
	queue_redraw()


func _physics_process(_delta: float) -> void:
	_is_late = true
	if is_instance_valid(_on):
		_under.follow(_on)
	if _lock_mark != null:
		var locked: FighterBody = body.lock.target
		var is_locked: bool = is_instance_valid(locked) and not body.is_dead()
		_lock_mark.tint = tint
		_lock_mark.tick(locked if is_locked else null)


func _find_place() -> void:
	var was_shown: bool = _is_shown
	_is_shown = false
	_chance = body.combo.get_chance() if computer == null and not body.is_dead() else -1
	if computer != null and not computer.shows_aim():
		return
	# A finisher finds its own way, there is nothing to aim.
	if body.finisher != null or body.is_dead() or not body.character.motion.has_look_target:
		return
	var landing: FighterBody.Landing = body.find_landing()
	_is_shown = true
	if landing.is_striking and (not _is_striking or landing.kind != _kind):
		_open = 1.0
	_is_near = landing.is_near
	_kind = landing.kind
	_is_striking = landing.is_striking
	var on: Node2D = landing.target.character if landing.target != null else body.character
	if on != _on:
		_on = on
		_under.follow(on)
	_spot = landing.place - on.global_position
	# It glides to a new place from where it was.
	_off = global_position - _under.find() - _spot
	if not was_shown or _off.length() > JUMPS_FROM or _is_striking:
		_off = Vector2.ZERO
	if computer == null and (device == null or device.has_free_cursor()):
		_show_cursor(NEAR if _is_near else FAR)


func _show_cursor(cursor: Texture2D) -> void:
	if cursor != _cursor:
		_cursor = cursor
		Input.set_custom_mouse_cursor(cursor, Input.CURSOR_ARROW, HOTSPOT)


func _draw() -> void:
	if not _is_shown:
		return
	var pixel: float = 1.0 / get_canvas_transform().get_scale().x
	var size: float = (STRIKING_SIZE if _is_striking else SIZE) * _share * pixel
	_draw_mark(Mark.NEAR if _is_near else Mark.FAR, Vector2.ZERO, size)
	if _chance >= 0:
		_draw_chance(size)
	if AttackBook.is_heavy(_kind):
		_draw_band(size)
		var from: float = -1.0 if _kind == AttackBook.Kind.OVERHEAD else 1.0
		_draw_mark(Mark.CLAW, Vector2(0.0, from * CLAW_AWAY * size), size * CLAW_SIZE, from > 0.0)


func _draw_chance(size: float) -> void:
	var place: Vector2 = Vector2(0.0, -CHANCE_AWAY * size)
	var glow: float = CHANCE_GLOW * size * _grown
	draw_circle(place, glow, INK, true, -1.0, true)
	draw_circle(place, glow * 0.94, CHANCE_COLOR.darkened(0.62), true, -1.0, true)
	draw_arc(place, glow * 0.92, 0.0, TAU, 32, CHANCE_COLOR, size * 0.07, true)
	# Its outline shrinks with it.
	draw_set_transform(place, 0.0, Vector2.ONE * CHANCE_SIZE * size * _grown)
	ComboStrip.draw_blow(self, _chance, Vector2.ZERO, 1.0)
	draw_set_transform(Vector2.ZERO)


## A heavy blow is told from a light one at a glance, from the moment that it is wound up.
func _draw_band(size: float) -> void:
	var away: float = size * BAND_AWAY * (1.0 + _open * _band_from)
	var width: float = size * BAND_WIDTH
	var fade: Color = Color(1.0, 1.0, 1.0, 1.0 - _open * 0.6)
	draw_arc(Vector2.ZERO, away, 0.0, TAU, 40, INK * fade, width + size * BAND_EDGE * 2.0, true)
	draw_arc(Vector2.ZERO, away, 0.0, TAU, 40, BAND * fade, width, true)


func _draw_mark(mark: Mark, place: Vector2, size: float, is_turned: bool = false) -> void:
	draw_set_transform(place, PI if is_turned else 0.0)
	draw_texture_rect_region(
		MARKS,
		Rect2(-size * 0.5, -size * 0.5, size, size),
		Rect2(mark * FRAME, 0.0, FRAME, FRAME),
		tint
	)
	draw_set_transform(Vector2.ZERO)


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
