class_name NameTag
extends Node2D
## Whose fighter this is, over the head. Two players can pick the same character.

const HEIGHT: float = 128.0
const FONT_SIZE: int = 32
## The font is drawn this much smaller, so that it stays sharp up close.
const FONT_SCALE: float = 0.32
## It never gets smaller on the screen than it is at this zoom.
const SMALLEST_AT_ZOOM: float = 1.7
const INK: Color = Color(0.05, 0.06, 0.1, 0.9)

@export var text: String = "P1"
@export var color: Color = Color.WHITE


func _ready() -> void:
	z_index = 20
	position.y = -HEIGHT


func _process(_delta: float) -> void:
	var zoom: float = get_canvas_transform().get_scale().x
	scale = Vector2.ONE * maxf(SMALLEST_AT_ZOOM / zoom, 1.0)


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE).x
	var place: Vector2 = Vector2(-width * 0.5, 0.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * FONT_SCALE)
	draw_string_outline(font, place, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, 12, INK)
	draw_string(font, place, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, color)
