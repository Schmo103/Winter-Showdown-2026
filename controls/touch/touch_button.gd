class_name TouchButton
extends RefCounted
## One round stone button of the [TouchControls]. What is held freezes over.
##
## Some have two more things to choose by sliding the thumb up or down, and say so at the top and the bottom.

## What a button does with a thumb that slides.
enum Slide {
	## Nothing. It counts at once.
	NONE,
	## The blow goes where the thumb flicks. It waits a moment for that.
	FLICK,
	## It counts at once and follows the thumb up and down while it is held.
	FOLLOW,
}

const PLAIN: Texture2D = preload("res://ui/pictures/button.png")
const ICED: Texture2D = preload("res://ui/pictures/button_iced.png")
## How much of its picture the stone fills.
const STONE_SHARE: float = 214.0 / 240.0
const RESTING: Color = Color(1.0, 1.0, 1.0, 0.78)
## How big the words and pictures are and where they are, as shares of the radius.
const WORD_SIZE: float = 0.4
const LEAST_WORD: float = 12.0
const WORD_AT: float = 0.68
const ICON_AT: float = -0.14
const ICON_SIZE: float = 0.0215
const SLIDE_ICON_SIZE: float = 0.018
const SLIDE_WORD_SIZE: float = 0.3
const UP_WORD_AT: float = -0.44
const DOWN_WORD_AT: float = 0.65
const MIDDLE_WORD_AT: float = 0.1
## The small arrows above and below the words.
const ARROW_AT: float = 0.8
const ARROW: PackedVector2Array = [Vector2(-0.13, 0.05), Vector2(0.0, -0.07), Vector2(0.13, 0.05)]

var action: StringName
var icon: TouchIcons.Icon
## What it says, or what up and what down on it mean and, if there is a third, what it is.
var words: PackedStringArray = []
var slide: Slide
## Where it is and how big.
var middle: Vector2
var radius: float = 1.0
## How big a point is, see [method TouchScreen.get_point].
var point: float = 1.0
## What it does now, or nothing if no thumb is on it or it still waits for a flick.
var doing: StringName = &""
## Where the thumb slid to: -1 up, 1 down.
var height: int = 0
var is_held: bool = false
## Where the thumb came down, and when in milliseconds.
var from: Vector2
var since: int = 0
## Until when it stays frozen after a short tap.
var glows_until: int = 0


func _init(
	action_now: StringName, icon_now: TouchIcons.Icon, words_now: PackedStringArray,
	slide_now: Slide = Slide.NONE
) -> void:
	action = action_now
	icon = icon_now
	words = words_now
	slide = slide_now


## Returns how far [param place] is from the edge of the button, or 0 on it.
func distance_to(place: Vector2) -> float:
	return maxf(place.distance_to(middle) - radius, 0.0)


func is_lit() -> bool:
	return is_held or Time.get_ticks_msec() < glows_until


func draw(canvas: CanvasItem) -> void:
	var lit: bool = is_lit()
	var size: Vector2 = Vector2.ONE * radius * 2.0 / STONE_SHARE
	canvas.draw_texture_rect(
		ICED if lit else PLAIN, Rect2(middle - size * 0.5, size), false, Color.WHITE if lit else RESTING
	)
	if slide == Slide.NONE:
		var has_word: bool = words[0] != ""
		var icon_at: Vector2 = middle + Vector2(0.0, radius * ICON_AT if has_word else 0.0)
		TouchIcons.draw(canvas, icon, icon_at, radius * ICON_SIZE)
		_write(canvas, words[0], WORD_AT, WORD_SIZE, Color.WHITE if lit else Ink.CREAM)
		return
	TouchIcons.draw(canvas, icon, middle, radius * SLIDE_ICON_SIZE)
	if words.size() > 2:
		_write(canvas, words[2], MIDDLE_WORD_AT, SLIDE_WORD_SIZE, Color.WHITE if lit else Ink.CREAM)
	for way: int in [-1, 1]:
		var color: Color = Ink.FROST if lit and height == way else Ink.CREAM
		var word: String = words[0] if way < 0 else words[1]
		_write(canvas, word, UP_WORD_AT if way < 0 else DOWN_WORD_AT, SLIDE_WORD_SIZE, color)
		var arrow: PackedVector2Array = []
		for corner: Vector2 in ARROW:
			arrow.append(middle + Vector2(corner.x, (ARROW_AT - corner.y) * way) * radius)
		canvas.draw_polyline(arrow, Ink.BLACK, 6.0, true)
		canvas.draw_polyline(arrow, color, 3.0, true)


func _write(canvas: CanvasItem, word: String, at: float, share: float, color: Color) -> void:
	if word == "":
		return
	var size: int = roundi(maxf(radius * share, LEAST_WORD * point))
	Ink.draw_text(
		canvas, Ink.TEXT_FONT, middle + Vector2(0.0, radius * at), word, size, color,
		HORIZONTAL_ALIGNMENT_CENTER
	)
