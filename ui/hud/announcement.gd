class_name Announcement
extends Control
## Big words on a torn strip of cloth, for what everyone has to know. A second line is smaller.

const CLOTH: Texture2D = preload("res://ui/pictures/streamer.png")
const CLOTH_SIZE: Vector2 = Vector2(624.0, 100.0)
const BIG: int = 50
const SMALL: int = 26
const SMALLEST: int = 26
const ROOM: float = 540.0
const UNROLL_TIME: float = 0.16

## Nothing is shown while it is empty.
var text: String = "":
	set(value):
		if value == text:
			return
		text = value
		visible = text != ""
		_unrolled = 0.0
		set_process(visible)
		queue_redraw()
## The color of the cloth.
var tint: Color = Ink.BANNER:
	set(value):
		tint = value
		queue_redraw()

var _unrolled: float = 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = text != ""
	set_process(false)


## Dips the cloth in the color of a player.
func dye(color: Color) -> void:
	tint = color.darkened(0.38)


func _process(delta: float) -> void:
	_unrolled = minf(_unrolled + delta / UNROLL_TIME, 1.0)
	queue_redraw()
	if _unrolled >= 1.0:
		set_process(false)


func _draw() -> void:
	var open: float = 1.0 - pow(1.0 - _unrolled, 3.0)
	var middle: Vector2 = Vector2(size.x * 0.5, CLOTH_SIZE.y * 0.5)
	draw_set_transform(middle, 0.0, Vector2(lerpf(0.3, 1.0, open), 1.0))
	Ink.draw_picture(self, CLOTH, -CLOTH_SIZE * 0.5, tint)
	draw_set_transform(middle, 0.0, Vector2.ONE * lerpf(1.25, 1.0, open))
	var lines: PackedStringArray = text.split("\n")
	var big: int = BIG if lines.size() == 1 else BIG - 8
	while big > SMALLEST and Ink.TITLE_FONT.get_string_size(
		lines[0], HORIZONTAL_ALIGNMENT_LEFT, -1.0, big
	).x > ROOM:
		big -= 2
	var base: float = big * 0.32 - (0.0 if lines.size() == 1 else 12.0)
	_write(lines[0], base, big, 12)
	if lines.size() > 1:
		_write(lines[1], base + 27.0, SMALL, 8)
	draw_set_transform(Vector2.ZERO)


func _write(line: String, y: float, letter_size: int, outline: int) -> void:
	Ink.draw_text(
		self, Ink.TITLE_FONT, Vector2(0.0, y), line, letter_size, Ink.CREAM,
		HORIZONTAL_ALIGNMENT_CENTER, outline
	)
