class_name StaminaBar
extends Control
## The stamina of [member fighter] as a chain: pale links are breath that is left, dark ones are
## spent. It turns red while the fighter is out of breath.

const LINKS: Texture2D = preload("res://ui/pictures/links.png")
const LENGTH: float = 238.0
const HIGH: float = 18.0
const FULL_TINT: Color = Color(0.66, 0.9, 1.0)
const SPENT_TINT: Color = Color(0.2, 0.21, 0.27)
const TIRED_TINT: Color = Color(1.0, 0.36, 0.3)
const NUMBER_SIZE: int = 17

@export var fighter: FighterController

## What was drawn last, to draw it again only when that has changed.
var _drawn: Vector2i = Vector2i(-1, -1)
var _was_tired: bool = false


func _init() -> void:
	custom_minimum_size = Vector2(120.0, HIGH)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	visible = fighter != null and fighter.stamina != null
	if not visible:
		return
	var now: Vector2i = Vector2i(roundi(fighter.stamina.amount), roundi(fighter.stamina_rules.most))
	var is_tired: bool = fighter.stamina.is_out_of_breath
	if now == _drawn and is_tired == _was_tired:
		return
	_drawn = now
	_was_tired = is_tired
	queue_redraw()


func _draw() -> void:
	var length: float = minf(size.x, LENGTH)
	var end: float = length * clampf(float(_drawn.x) / maxf(_drawn.y, 1.0), 0.0, 1.0)
	var tint: Color = TIRED_TINT if _was_tired else FULL_TINT
	Ink.draw_part(self, LINKS, Vector2(end, 0.0), Rect2(end, 0.0, length - end, HIGH), SPENT_TINT)
	Ink.draw_part(self, LINKS, Vector2.ZERO, Rect2(0.0, 0.0, end, HIGH), tint)
	Ink.draw_text(
		self, Ink.TEXT_FONT, Vector2(10.0, 14.5), str(maxi(_drawn.x, 0)), NUMBER_SIZE,
		Color(1.0, 0.75, 0.7) if _was_tired else Color.WHITE
	)
