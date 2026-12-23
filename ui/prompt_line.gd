@tool
class_name PromptLine
extends Control
## Text with pictures of the buttons it talks about: keys are written as [code][Space][/code] and
## the buttons of a controller as [code](A)[/code].

const PAD_COLORS: Dictionary[String, Color] = {
	"A": Color(0.45, 0.72, 0.3),
	"B": Color(0.84, 0.28, 0.22),
	"X": Color(0.3, 0.55, 0.86),
	"Y": Color(0.92, 0.7, 0.22),
}
const KEY_COLOR: Color = Color(0.86, 0.82, 0.73)
const KEY_SIDE: Color = Color(0.47, 0.42, 0.36)
const PAD_COLOR: Color = Color(0.33, 0.35, 0.4)
const GAP: float = 5.0


class Piece:
	extends RefCounted
	enum Kind { TEXT, KEY, PAD }
	var kind: Kind = Kind.TEXT
	var text: String
	var width: float


@export_multiline var text: String = "":
	set(value):
		if value != text:
			text = value
			_read()
@export_range(8, 40) var font_size: int = 17:
	set(value):
		font_size = value
		_read()
@export var alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT:
	set(value):
		alignment = value
		queue_redraw()
@export var color: Color = Ink.CREAM:
	set(value):
		color = value
		queue_redraw()

var _lines: Array[Array] = []
var _widths: PackedFloat32Array = []
static var _pattern: RegEx = RegEx.create_from_string("\\[([^\\]]+)\\]|\\(([A-Z][A-Za-z -]{0,9})\\)")


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _get_minimum_size() -> Vector2:
	return Vector2(0.0, _lines.size() * _get_line_height())


## Returns how much room the longest line takes.
func get_text_width() -> float:
	var widest: float = 0.0
	for width: float in _widths:
		widest = maxf(widest, width)
	return widest


func _get_line_height() -> float:
	return font_size * 1.5


func _read() -> void:
	_lines.clear()
	_widths.clear()
	for line: String in text.split("\n") if text != "" else PackedStringArray():
		var pieces: Array[Piece] = []
		var from: int = 0
		for found: RegExMatch in _pattern.search_all(line):
			_add(pieces, Piece.Kind.TEXT, line.substr(from, found.get_start() - from))
			if found.get_string(1) != "":
				_add(pieces, Piece.Kind.KEY, found.get_string(1))
			else:
				_add(pieces, Piece.Kind.PAD, found.get_string(2))
			from = found.get_end()
		_add(pieces, Piece.Kind.TEXT, line.substr(from))
		var width: float = 0.0
		for piece: Piece in pieces:
			width += piece.width
		_lines.append(pieces)
		_widths.append(width)
	update_minimum_size()
	queue_redraw()


func _add(pieces: Array[Piece], kind: Piece.Kind, content: String) -> void:
	if content == "":
		return
	var piece: Piece = Piece.new()
	piece.kind = kind
	piece.text = content
	var wide: float = Ink.TEXT_FONT.get_string_size(
		content, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size if kind == Piece.Kind.TEXT else _cap_size()
	).x
	if kind != Piece.Kind.TEXT:
		wide = maxf(wide + font_size * 0.6, font_size * 1.2)
	piece.width = wide
	pieces.append(piece)


func _cap_size() -> int:
	return roundi(font_size * 0.88)


func _draw() -> void:
	var line_height: float = _get_line_height()
	for index: int in _lines.size():
		# A line that is too long gets smaller instead of running out of its place.
		var fit: float = minf(1.0, size.x / maxf(_widths[index], 1.0)) if size.x > 0.0 else 1.0
		var x: float = 0.0
		if alignment == HORIZONTAL_ALIGNMENT_CENTER:
			x = (size.x - _widths[index] * fit) * 0.5
		elif alignment == HORIZONTAL_ALIGNMENT_RIGHT:
			x = size.x - _widths[index] * fit
		var middle: float = (index + 0.5) * line_height
		draw_set_transform(Vector2(x, middle), 0.0, Vector2.ONE * fit)
		var at: float = 0.0
		for piece: Piece in _lines[index]:
			if piece.kind == Piece.Kind.TEXT:
				var base: Vector2 = Vector2(at, font_size * 0.32)
				Ink.draw_text(self, Ink.TEXT_FONT, base, piece.text, font_size, color)
			else:
				_draw_button(piece, at)
			at += piece.width
	draw_set_transform(Vector2.ZERO)


func _draw_button(piece: Piece, x: float) -> void:
	var high: float = font_size * 1.18
	var place: Rect2 = Rect2(x + 1.0, -high * 0.5, piece.width - 2.0, high)
	var letter: Color = Ink.BLACK
	if piece.kind == Piece.Kind.KEY:
		_draw_cap(place.grow(1.5), Ink.BLACK, 4.0)
		_draw_cap(place, KEY_SIDE, 3.0)
		_draw_cap(place.grow_individual(-1.0, -0.5, -1.0, -high * 0.16), KEY_COLOR, 3.0)
	elif PAD_COLORS.has(piece.text):
		var center: Vector2 = place.get_center()
		draw_circle(center, high * 0.5 + 1.8, Ink.BLACK, true, -1.0, true)
		draw_circle(center, high * 0.5, PAD_COLORS[piece.text].darkened(0.35), true, -1.0, true)
		draw_circle(center + Vector2(0.5, -0.8), high * 0.43, PAD_COLORS[piece.text], true, -1.0, true)
	else:
		_draw_cap(place.grow(1.5), Ink.BLACK, high * 0.5)
		_draw_cap(place, PAD_COLOR, high * 0.5)
		letter = Ink.CREAM
	var cap: int = _cap_size()
	var wide: float = Ink.TEXT_FONT.get_string_size(
		piece.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, cap
	).x
	var base: Vector2 = Vector2(place.get_center().x - wide * 0.5, cap * 0.29)
	draw_string(Ink.TEXT_FONT, base, piece.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, cap, letter)


## Draws a box with cut corners.
func _draw_cap(box: Rect2, tint: Color, cut: float) -> void:
	var c: float = minf(cut, minf(box.size.x, box.size.y) * 0.5 - 0.1)
	var a: Vector2 = box.position
	var b: Vector2 = box.end
	draw_colored_polygon(
		[
			Vector2(a.x + c, a.y), Vector2(b.x - c, a.y), Vector2(b.x, a.y + c), Vector2(b.x, b.y - c),
			Vector2(b.x - c, b.y), Vector2(a.x + c, b.y), Vector2(a.x, b.y - c), Vector2(a.x, a.y + c),
		],
		tint
	)
