class_name ComboStrip
extends Control
## The combo of a weapon in pictures, first to last: a blade that stabs for a light blow, a red swing from
## above or from below for a heavy one, and under each the button for it. The last one, which hits hardest,
## is the biggest.

const TITLE: String = "Combo"
const TITLE_AT: float = 15.0
const TITLE_SIZE: int = 21
const ICON_AT: float = 45.0
const BUTTON_AT: float = 83.0
## The most room that one blow takes.
const WIDEST: float = 74.0
const LAST_SCALE: float = 1.2
const FEW_SCALE: float = 1.1
const INK: float = 5.0
const BAND: Color = Color(0.075, 0.07, 0.1)
const BAND_TOP: float = 8.0
const BAND_CUT: float = 9.0
const STEEL: Color = Color(0.72, 0.78, 0.86)
const STEEL_SHADE: Color = Color(0.42, 0.47, 0.57)
const GARNET: Color = Color(0.8, 0.19, 0.28)
const GARNET_SHADE: Color = Color(0.45, 0.09, 0.17)
const STAB: PackedVector2Array = [
	Vector2(25, 0), Vector2(9, -9), Vector2(5, -4), Vector2(-24, -2), Vector2(-24, 2), Vector2(5, 4),
	Vector2(9, 9),
]
const STAB_SHADE: PackedVector2Array = [
	Vector2(25, 0), Vector2(-24, 0), Vector2(-24, 2), Vector2(5, 4), Vector2(9, 9)
]
## A swing goes around this point, from and to these angles, and gets this wide.
const SWING_CENTER: Vector2 = Vector2(-4, 14)
const SWING_RADIUS: float = 24.0
const SWING_FROM: float = deg_to_rad(-172.0)
const SWING_TO: float = deg_to_rad(-30.0)
const SWING_WIDE: float = 11.0
const SWING_TIP: float = deg_to_rad(36.0)
const SWING_BARB: float = 6.0
const SWING_STEPS: int = 12
## By [enum AttackBook.Kind].
const PAD_BUTTONS: PackedStringArray = ["(RT)", "(RB)", "(LB)"]
const BUTTON_SIZE: int = 15
const MOUSE: Vector2 = Vector2(17.0, 23.0)
const MOUSE_COLOR: Color = Color(0.86, 0.82, 0.73)
const MOUSE_DARK: Color = Color(0.42, 0.38, 0.36)

var _combo: PackedInt32Array = []
var _is_pad: bool = false
var _buttons: Array[PromptLine] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shows [param combo], the [enum AttackBook.Kind] of each blow, with the buttons of a gamepad or a mouse.
func show_combo(combo: PackedInt32Array, is_pad: bool) -> void:
	_combo = combo
	_is_pad = is_pad
	for button: PromptLine in _buttons:
		button.queue_free()
	_buttons.clear()
	for index: int in combo.size() if is_pad else 0:
		var button: PromptLine = PromptLine.new()
		button.font_size = BUTTON_SIZE
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.text = PAD_BUTTONS[combo[index]]
		add_child(button)
		button.size = Vector2(_step(), BUTTON_SIZE * 1.5)
		button.position = Vector2(_middle_of(index), BUTTON_AT) - button.size * 0.5
		_buttons.append(button)
	queue_redraw()


func _step() -> float:
	return minf(size.x / maxf(_combo.size(), 1.0), WIDEST)


func _middle_of(index: int) -> float:
	return size.x * 0.5 + (index - (_combo.size() - 1) * 0.5) * _step()


func _draw() -> void:
	_draw_band()
	var middle: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER
	Ink.draw_text(
		self, Ink.TITLE_FONT, Vector2(size.x * 0.5, TITLE_AT), TITLE, TITLE_SIZE, Ink.CREAM, middle, 8
	)
	for index: int in _combo.size():
		var x: float = _middle_of(index)
		var is_last: bool = index == _combo.size() - 1
		var grown: float = FEW_SCALE if _combo.size() < 4 else 0.9
		grown *= LAST_SCALE if is_last else 1.0
		_draw_blow(_combo[index], Vector2(x, ICON_AT), grown)
		if not is_last:
			_draw_arrow(Vector2(x + _step() * 0.5, BUTTON_AT))
		if not _is_pad:
			_draw_mouse(_combo[index], Vector2(x, BUTTON_AT))


func _draw_band() -> void:
	var from: Vector2 = Vector2(0.0, BAND_TOP)
	var to: Vector2 = size
	var band: PackedVector2Array = [
		from + Vector2(BAND_CUT, 0.0), Vector2(to.x - BAND_CUT, from.y), Vector2(to.x, from.y + BAND_CUT),
		Vector2(to.x, to.y - BAND_CUT), to - Vector2(BAND_CUT, 0.0), Vector2(BAND_CUT, to.y),
		Vector2(0.0, to.y - BAND_CUT), from + Vector2(0.0, BAND_CUT),
	]
	draw_colored_polygon(band, BAND)
	draw_polyline(band + PackedVector2Array([band[0]]), Ink.BLACK, 3.0, true)


func _draw_blow(kind: int, place: Vector2, grown: float) -> void:
	var is_up: bool = kind == AttackBook.Kind.OVERHEAD
	if not AttackBook.is_heavy(kind):
		_draw_inked(STAB, STAB_SHADE, STEEL, STEEL_SHADE, place, Vector2.ONE * grown)
		return
	var turned: Vector2 = Vector2(grown, grown if is_up else -grown)
	_draw_inked(_swing(0.0), _swing(0.55), GARNET, GARNET_SHADE, place, turned)


## Returns a swing from above that ends in a point. [param inward] leaves out that share of its outer side.
func _swing(inward: float) -> PackedVector2Array:
	var outer: PackedVector2Array = []
	var inner: PackedVector2Array = []
	for step: int in SWING_STEPS + 1:
		var share: float = float(step) / SWING_STEPS
		var way: Vector2 = Vector2.from_angle(lerpf(SWING_FROM, SWING_TO, share))
		var wide: float = SWING_WIDE * sqrt(share)
		outer.append(SWING_CENTER + way * (SWING_RADIUS + wide * (0.5 - inward)))
		inner.append(SWING_CENTER + way * (SWING_RADIUS - wide * 0.5))
	var end: Vector2 = Vector2.from_angle(SWING_TO)
	var half: float = SWING_WIDE * 0.5 + SWING_BARB
	if inward <= 0.0:
		outer.append(SWING_CENTER + end * (SWING_RADIUS + half))
	outer.append(SWING_CENTER + Vector2.from_angle(SWING_TO + SWING_TIP) * SWING_RADIUS)
	outer.append(SWING_CENTER + end * (SWING_RADIUS - half))
	inner.reverse()
	# It begins in a point too.
	inner.resize(inner.size() - 1)
	return outer + inner


func _draw_inked(
	shape: PackedVector2Array, shade: PackedVector2Array, light: Color, dark: Color, place: Vector2,
	grown: Vector2
) -> void:
	var where: Transform2D = Transform2D(0.0, grown, 0.0, place)
	var whole: PackedVector2Array = where * shape
	draw_polyline(whole + PackedVector2Array([whole[0], whole[1]]), Ink.BLACK, INK, true)
	draw_colored_polygon(whole, light)
	draw_colored_polygon(where * shade, dark)


func _draw_arrow(place: Vector2) -> void:
	var line: PackedVector2Array = [
		place + Vector2(-3, -5), place + Vector2(3, 0), place + Vector2(-3, 5)
	]
	draw_polyline(line, Ink.FADED, 2.5, true)


## Draws a mouse with what [param kind] takes lit up: its left button, or the wheel up or down.
func _draw_mouse(kind: int, place: Vector2) -> void:
	var half: Vector2 = MOUSE * 0.5
	var body: PackedVector2Array = [
		Vector2(-half.x + 4, -half.y), Vector2(half.x - 4, -half.y), Vector2(half.x, -half.y + 5),
		Vector2(half.x, half.y - 6), Vector2(half.x - 5, half.y), Vector2(-half.x + 5, half.y),
		Vector2(-half.x, half.y - 6), Vector2(-half.x, -half.y + 5),
	]
	var where: Transform2D = Transform2D(0.0, place)
	var edge: PackedVector2Array = where * body
	var is_light: bool = not AttackBook.is_heavy(kind)
	draw_polyline(edge + PackedVector2Array([edge[0], edge[1]]), Ink.BLACK, 4.0, true)
	draw_colored_polygon(edge, MOUSE_COLOR if is_light else MOUSE_COLOR.darkened(0.12))
	if is_light:
		var button: PackedVector2Array = [
			Vector2(-half.x + 4, -half.y), Vector2(0, -half.y), Vector2(0, -1), Vector2(-half.x, -1),
			Vector2(-half.x, -half.y + 5),
		]
		draw_colored_polygon(where * button, GARNET)
	draw_line(place + Vector2(-half.x, -1), place + Vector2(half.x, -1), Ink.BLACK, 1.5)
	draw_line(place + Vector2(0, -half.y), place + Vector2(0, -1), Ink.BLACK, 1.5)
	if is_light:
		return
	draw_line(place + Vector2(0, -8), place + Vector2(0, -3), Ink.BLACK, 6.0)
	draw_line(place + Vector2(0, -7.5), place + Vector2(0, -3.5), GARNET, 3.0)
	var up: float = -1.0 if kind == AttackBook.Kind.OVERHEAD else 1.0
	var side: Vector2 = place + Vector2(half.x + 8.0, 0.0)
	var arrow: PackedVector2Array = [
		side + Vector2(0, 8 * up), side + Vector2(5, 1 * up), side + Vector2(1.5, 1 * up),
		side + Vector2(1.5, -7 * up), side + Vector2(-1.5, -7 * up), side + Vector2(-1.5, 1 * up),
		side + Vector2(-5, 1 * up),
	]
	draw_polyline(arrow + PackedVector2Array([arrow[0], arrow[1]]), Ink.BLACK, 4.0, true)
	draw_colored_polygon(arrow, MOUSE_COLOR)
