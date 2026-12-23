class_name StaminaBar
extends Control
## The stamina of [member fighter] as a blade of ice in an iron case, under the red one of its health.
##
## It gets shorter as breath is spent, and what was just spent lights up white for a moment. While
## the fighter is out of breath it turns violet and beats, until they can act again.

const CASE: Texture2D = preload("res://ui/pictures/stamina_case.png")
const ICE: Texture2D = preload("res://ui/pictures/stamina_ice.png")
const HIGH: float = 22.0
## How long the pictures are, and between where the ice lies in them.
const LENGTH: float = 248.0
const ICE_END: float = 238.5
const TOP: float = 3.0
const CASE_HIGH: float = 15.0
const EDGE: float = 2.0
## The bright end of the ice, from its top to its bottom.
const FRONT: Vector2 = Vector2(5.4, 15.6)
const SPENT_TINT: Color = Color(3.0, 3.0, 3.0)
const TIRED_DARK: Color = Color(1.15, 0.42, 0.74)
const TIRED_BRIGHT: Color = Color(1.7, 0.72, 0.95)
const CASE_DARK: Color = Color(1.3, 0.9, 1.5)
const CASE_BRIGHT: Color = Color(2.5, 1.4, 3.0)
const BEATS: float = 2.4
const FADES_AFTER: float = 0.2
const FADES_PER_SECOND: float = 0.3
const CATCHES_UP: float = 9.0
## What is lost at once by a strike or a roll, as a share of the bar. It is seen for longer.
const BLOW: float = 0.04
## More than running takes per second, so that it does not count as a blow when frames are slow.
const STEADY: float = 0.4
## Changes smaller than this, in pixels, are not drawn.
const STEP: float = 0.4

@export var fighter: FighterController

var _share: float = 1.0
var _spent: float = 1.0
## What it was a frame ago.
var _last_share: float = 1.0
var _wait: float = 0.0
var _beat: float = 0.0
var _is_tired: bool = false


func _init() -> void:
	custom_minimum_size = Vector2(120.0, HIGH)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	visible = fighter != null and fighter.stamina != null
	if not visible:
		return
	var share: float = clampf(fighter.stamina.amount / maxf(fighter.stamina_rules.most, 1.0), 0.0, 1.0)
	var is_tired: bool = fighter.stamina.is_out_of_breath
	var needs_drawing: bool = is_tired or is_tired != _is_tired
	if _last_share - share > BLOW + STEADY * delta:
		_wait = FADES_AFTER
	_last_share = share
	_wait -= delta
	if _spent > share and (_wait <= 0.0 or is_tired):
		# The further behind it is the faster it follows, so that running never leaves a long trail.
		_spent -= maxf(FADES_PER_SECOND, (_spent - share) * CATCHES_UP) * delta
		needs_drawing = true
	_spent = maxf(_spent, share)
	if absf(share - _share) * size.x > STEP or (share != _share and (share == 0.0 or share == 1.0)):
		_share = share
		needs_drawing = true
	_is_tired = is_tired
	_beat = fmod(_beat + delta * BEATS, 1.0) if is_tired else 0.0
	if needs_drawing:
		queue_redraw()


func _draw() -> void:
	var length: float = minf(size.x, LENGTH)
	# A shorter one is cut at the left, so that it keeps its tip.
	var skipped: float = LENGTH - length
	var usable: float = ICE_END - skipped - EDGE
	var glow: float = 0.5 + 0.5 * cos(_beat * TAU)
	var case_tint: Color = CASE_DARK.lerp(CASE_BRIGHT, glow) if _is_tired else Color.WHITE
	Ink.draw_part(self, CASE, Vector2.ZERO, Rect2(skipped, 0.0, length, HIGH), case_tint)
	draw_rect(Rect2(0.0, TOP - 1.5, EDGE, CASE_HIGH + 3.0), Ink.BLACK)
	var end: float = usable * _share
	var spent_end: float = usable * _spent
	var tint: Color = TIRED_DARK.lerp(TIRED_BRIGHT, glow) if _is_tired else Color.WHITE
	_draw_ice(skipped, 0.0, end, tint)
	if spent_end > end:
		_draw_ice(skipped, end, spent_end, SPENT_TINT)
	elif _share > 0.0 and _share < 0.97:
		draw_line(Vector2(EDGE + end, FRONT.x), Vector2(EDGE + end, FRONT.y), Color.WHITE, 2.0)


func _draw_ice(skipped: float, from: float, to: float, tint: Color) -> void:
	var part: Rect2 = Rect2(skipped + EDGE + from, 0.0, to - from, HIGH)
	Ink.draw_part(self, ICE, Vector2(EDGE + from, 0.0), part, tint)
