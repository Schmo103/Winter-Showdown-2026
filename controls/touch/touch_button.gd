class_name TouchButton
extends RefCounted
## One stone button of the [TouchControls]. It can have several parts from top to bottom, and then also says
## which of them the thumb is on. What is held freezes over.

const PLAIN: Texture2D = preload("res://ui/pictures/tile.png")
const ICED: Texture2D = preload("res://ui/pictures/tile_iced.png")
const CORNER: float = 15.0
const RESTING: Color = Color(1.0, 1.0, 1.0, 0.72)
const GROOVE: Color = Color(0.36, 0.4, 0.49, 0.7)
## How big the word and the picture are, and where they are, as shares of the height of a part.
const WORD_SIZE: float = 0.25
const WORD_AT: float = 0.87
const ICON_AT: float = 0.4
const ICON_SIZE: float = 0.0125

var action: StringName
var icon: TouchIcons.Icon
## One word for each part.
var words: PackedStringArray = []
## Whether sliding to another part while it is held changes to that one.
var slides: bool = false
var place: Rect2
## The part that is held, or -1.
var held: int = -1

static var _plain: SliceBox = _make_box(PLAIN)
static var _iced: SliceBox = _make_box(ICED)


func _init(
	action_now: StringName, icon_now: TouchIcons.Icon, words_now: PackedStringArray, slides_now: bool = false
) -> void:
	action = action_now
	icon = icon_now
	words = words_now
	slides = slides_now


## Returns which part is at the height of [param point].
func find_part(point: Vector2) -> int:
	var share: float = (point.y - place.position.y) / place.size.y
	return clampi(floori(share * words.size()), 0, words.size() - 1)


## Returns how far [param point] is from the button.
func distance_to(point: Vector2) -> float:
	return point.distance_to(point.clamp(place.position, place.end))


func draw(canvas: CanvasItem) -> void:
	_plain.tint = RESTING
	canvas.draw_style_box(_plain, place)
	var high: float = place.size.y / words.size()
	for part: int in words.size():
		var top: float = place.position.y + part * high
		if part > 0:
			var from: Vector2 = Vector2(place.position.x + CORNER, top)
			canvas.draw_line(from, Vector2(place.end.x - CORNER, top), GROOVE, 2.0)
	for part: int in words.size():
		var box: Rect2 = Rect2(place.position + Vector2(0.0, part * high), Vector2(place.size.x, high))
		if part == held:
			canvas.draw_style_box(_iced, box)
		var middle: float = box.get_center().x
		TouchIcons.draw(canvas, icon, Vector2(middle, box.position.y + high * ICON_AT), high * ICON_SIZE)
		Ink.draw_text(
			canvas, Ink.TEXT_FONT, Vector2(middle, box.position.y + high * WORD_AT), words[part],
			roundi(high * WORD_SIZE), Color.WHITE if part == held else Ink.CREAM,
			HORIZONTAL_ALIGNMENT_CENTER
		)


static func _make_box(picture: Texture2D) -> SliceBox:
	var box: SliceBox = SliceBox.new()
	box.picture = picture
	box.sides = Vector4.ONE * CORNER
	return box
