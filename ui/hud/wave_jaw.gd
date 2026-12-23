class_name WaveJaw
extends Control
## The wave and how many enemies are left of it, as the upper jaw of a dragon. Every enemy is a
## tooth, and a tooth falls out with each one that dies.

const JAW: Texture2D = preload("res://ui/pictures/jaw.png")
const TOOTH: Texture2D = preload("res://ui/pictures/tooth.png")
const JAW_SIZE: Vector2 = Vector2(348.0, 72.0)
const TOOTH_SIZE: Vector2 = Vector2(21.0, 31.0)
## Where the teeth stand, between the ends of the jaw.
const ROW: Vector2 = Vector2(34.0, 314.0)
const GUM: float = 60.0
## More than this do not fit. The number still counts all of them.
const MOST_TEETH: int = 18
const FALL_TIME: float = 0.9
const GRAVITY: float = 420.0


class Falling:
	extends RefCounted
	var place: Vector2
	var speed: Vector2
	var turn: float
	var age: float = 0.0


var _wave: int = 0
var _left: int = 0
var _total: int = 0
var _kills: int = 0
var _falling: Array[Falling] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


## Shows that [param left] of the [param total] enemies of [param wave] still stand.
func show_wave(wave: int, left: int, total: int, kills: int) -> void:
	if wave == _wave and left == _left and total == _total and kills == _kills:
		return
	if wave == _wave and total == _total:
		for tooth: int in range(mini(left, MOST_TEETH), mini(_left, MOST_TEETH)):
			_drop(tooth)
	_wave = wave
	_left = left
	_total = total
	_kills = kills
	queue_redraw()


func _drop(tooth: int) -> void:
	var fallen: Falling = Falling.new()
	fallen.place = _find_place(tooth)
	fallen.speed = Vector2(randf_range(-40.0, 40.0), -60.0)
	fallen.turn = randf_range(-7.0, 7.0)
	_falling.append(fallen)
	set_process(true)


func _process(delta: float) -> void:
	for index: int in range(_falling.size() - 1, -1, -1):
		var fallen: Falling = _falling[index]
		fallen.age += delta
		fallen.speed.y += GRAVITY * delta
		fallen.place += fallen.speed * delta
		if fallen.age > FALL_TIME:
			_falling.remove_at(index)
	set_process(not _falling.is_empty())
	queue_redraw()


## Returns where the middle of a tooth is at the gum. The row empties from the outside in.
func _find_place(tooth: int) -> Vector2:
	var count: int = mini(_total, MOST_TEETH)
	var middle: float = (ROW.x + ROW.y) * 0.5
	var gap: float = minf((ROW.y - ROW.x) / maxf(count, 1.0), 30.0)
	var side: float = 1.0 if tooth % 2 == 0 else -1.0
	var step: float = ceilf(tooth * 0.5) if count % 2 == 1 else floorf(tooth * 0.5) + 0.5
	if count % 2 == 1:
		side = -side
	return Vector2(middle + side * step * gap, GUM)


func _draw() -> void:
	var corner: Vector2 = Vector2((size.x - JAW_SIZE.x) * 0.5, 0.0)
	draw_set_transform(corner)
	for tooth: int in mini(_left, MOST_TEETH):
		Ink.draw_picture(self, TOOTH, _find_place(tooth) - Vector2(TOOTH_SIZE.x * 0.5, 3.0))
	Ink.draw_picture(self, JAW, Vector2.ZERO)
	var center: float = JAW_SIZE.x * 0.5
	Ink.draw_text(
		self, Ink.TITLE_FONT, Vector2(center, 42.0), "Wave %d" % _wave, 30, Ink.CREAM,
		HORIZONTAL_ALIGNMENT_CENTER, 9
	)
	Ink.draw_text(
		self, Ink.TEXT_FONT, Vector2(JAW_SIZE.x + 6.0, 62.0), "%d left" % _left, 20, Ink.CREAM
	)
	Ink.draw_text(
		self, Ink.TEXT_FONT, Vector2(-6.0, 62.0), "%d killed" % _kills, 20, Ink.FADED,
		HORIZONTAL_ALIGNMENT_RIGHT
	)
	for fallen: Falling in _falling:
		draw_set_transform(corner + fallen.place, fallen.turn * fallen.age)
		var fade: Color = Color(1.0, 1.0, 1.0, 1.0 - fallen.age / FALL_TIME)
		Ink.draw_picture(self, TOOTH, -TOOTH_SIZE * 0.5, fade)
	draw_set_transform(Vector2.ZERO)
