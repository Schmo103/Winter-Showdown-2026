class_name TouchStick
extends Control
## The stick for the left thumb. It comes to wherever the thumb touches down, and rests in the corner.
##
## Inside its ring the fighter walks. Pushed past the ring they run.

## How far the thumb goes until the fighter walks at full speed and until they run, and how far it gets from
## the middle before the stick comes along, in points.
const WALKS_AT: float = 26.0
const RUNS_AT: float = 58.0
const FOLLOWS_AT: float = 84.0
## Less than this is no push, as a share of a full one.
const SLACK: float = 0.3
## How far up or down the thumb has to go to climb or to crouch, in points, and how steep that has to be.
const CLIMBS_AT: float = 30.0
const STEEP: float = 0.7
const KNOB: float = 25.0
const RESTING: float = 0.55
const STONE: Color = Color(0.12, 0.125, 0.16, 0.75)
const EDGE: Color = Color(0.36, 0.4, 0.49)
const KNOB_COLOR: Color = Color(0.42, 0.47, 0.57)
const KNOB_LIGHT: Color = Color(0.62, 0.68, 0.76)

## From -1 to 1 on both axes.
var push: Vector2 = Vector2.ZERO
var runs: bool = false
## Where it is while no thumb is on it.
var home: Vector2 = Vector2.ZERO
## How big a point is, see [method TouchScreen.get_point].
var point: float = 1.0

var _middle: Vector2 = Vector2.ZERO
var _thumb: Vector2 = Vector2.ZERO
var _is_held: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func grab(thumb: Vector2) -> void:
	_is_held = true
	_middle = thumb
	move(thumb)


func move(thumb: Vector2) -> void:
	_thumb = thumb
	var away: Vector2 = (thumb - _middle) / point
	if away.length() > FOLLOWS_AT:
		# So that turning around is always the same short way.
		_middle = thumb - away.normalized() * FOLLOWS_AT * point
		away = away.normalized() * FOLLOWS_AT
	push.x = clampf(away.x / WALKS_AT, -1.0, 1.0)
	if absf(push.x) < SLACK:
		push.x = 0.0
	push.y = 0.0
	if absf(away.y) >= CLIMBS_AT and absf(away.y) >= absf(away.x) * STEEP:
		push.y = signf(away.y)
	runs = absf(away.x) >= RUNS_AT
	queue_redraw()


func let_go() -> void:
	_is_held = false
	push = Vector2.ZERO
	runs = false
	queue_redraw()


func _draw() -> void:
	var middle: Vector2 = _middle if _is_held else home
	var thumb: Vector2 = _thumb if _is_held else home
	var fade: Color = Color(1.0, 1.0, 1.0, 1.0 if _is_held else RESTING)
	var ring: float = RUNS_AT * point
	draw_circle(middle, ring, STONE * fade, true, -1.0, true)
	draw_arc(middle, ring, 0.0, TAU, 48, Ink.BLACK * fade, 7.0, true)
	draw_arc(middle, ring, 0.0, TAU, 48, (Ink.FROST if runs else EDGE) * fade, 3.0, true)
	var knob: float = KNOB * point
	draw_circle(thumb, knob + 3.0, Ink.BLACK * fade, true, -1.0, true)
	draw_circle(thumb, knob, (Ink.FROST.darkened(0.3) if runs else KNOB_COLOR) * fade, true, -1.0, true)
	draw_circle(
		thumb - Vector2.ONE * knob * 0.12, knob * 0.76, (Ink.FROST if runs else KNOB_LIGHT) * fade, true, -1.0,
		true
	)
