class_name Ink
extends RefCounted
## The letters, colors and measures that all of the interface shares.

const TEXT_FONT: Font = preload("res://ui/fonts/text.tres")
const TITLE_FONT: Font = preload("res://ui/fonts/title.tres")
## The pictures are made at twice the size they are shown at, so that they stay sharp on a big
## screen.
const PICTURE_SCALE: float = 0.5

const BLACK: Color = Color(0.05, 0.045, 0.063)
const CREAM: Color = Color(0.95, 0.91, 0.83)
const FADED: Color = Color(0.74, 0.72, 0.7)
const EMBER: Color = Color(1.0, 0.72, 0.32)
const BLOOD: Color = Color(0.86, 0.2, 0.16)
const FROST: Color = Color(0.72, 0.87, 0.98)
## The cloth of an announcement that is nobody's in particular.
const BANNER: Color = Color(0.66, 0.2, 0.17)


## Draws [param picture] at the size it is meant to be seen, with its top left corner at
## [param place].
static func draw_picture(
	canvas: CanvasItem, picture: Texture2D, place: Vector2, tint: Color = Color.WHITE
) -> void:
	canvas.draw_texture_rect(
		picture, Rect2(place, picture.get_size() * PICTURE_SCALE), false, tint
	)


## Draws the part of [param picture] in [param part], which is measured as it is seen.
static func draw_part(
	canvas: CanvasItem, picture: Texture2D, place: Vector2, part: Rect2, tint: Color = Color.WHITE
) -> void:
	if part.size.x <= 0.0 or part.size.y <= 0.0:
		return
	var source: Rect2 = Rect2(part.position / PICTURE_SCALE, part.size / PICTURE_SCALE)
	canvas.draw_texture_rect_region(picture, Rect2(place, part.size), source, tint)


## Writes [param text] with an ink outline. [param place] is on the base line, at the left end, or
## in the middle or at the right end if [param alignment] says so.
static func draw_text(
	canvas: CanvasItem,
	font: Font,
	place: Vector2,
	text: String,
	size: int,
	color: Color = CREAM,
	alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT,
	outline: int = 6
) -> void:
	if alignment != HORIZONTAL_ALIGNMENT_LEFT:
		var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x
		place.x -= width * (0.5 if alignment == HORIZONTAL_ALIGNMENT_CENTER else 1.0)
	var edge: Color = Color(BLACK, color.a)
	canvas.draw_string_outline(
		font, place, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, outline, edge
	)
	canvas.draw_string(font, place, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, color)
