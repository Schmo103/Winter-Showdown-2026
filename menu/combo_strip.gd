class_name ComboStrip
extends Control
## The combos of a weapon in pictures, one below the other: for each step a blade that stabs for a light blow, a
## red swing from above or from below for a heavy one, a boot for a kick or a shield for a block, with the button
## for it beside it. Above stand the name of the finisher that it ends in and, if that only comes at certain
## moments, when.

const TITLE_SIZE: int = 17
## How far apart the two combos are, and where things are in each, from its top.
const ROW: float = 44.0
const TITLE_AT: float = 14.0
const ICON_AT: float = 31.0
## Where the line about the moment is, and how far it moves the pictures down.
const WORDS_AT: float = 28.0
const WORDS_HIGH: float = 14.0
const WORDS_SIZE: int = 15
const WORDS_COLOR: Color = Color(0.98, 0.78, 0.36)
## How big the blade or swing is drawn, how much of the room of a blow it takes from the left, and where the
## button and the arrow to the next blow are.
const ICON_SCALE: float = 0.56
const ICON_LEFT: float = 0.26
const BUTTON_LEFT: float = 0.59
## Where the blade or swing is when there is no button beside it.
const ICON_ALONE: float = 0.46
const NEXT_LEFT: float = 0.955
const BUTTON_SCALE: float = 0.8
## The most room that one blow takes.
const WIDEST: float = 86.0
const LAST_SCALE: float = 1.15
const INK: float = 5.0
const BAND: Color = Color(0.075, 0.07, 0.1)
const BAND_TOP: float = 0.0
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
const PAD_BUTTONS: PackedStringArray = ["(RT)", "(RB)", "(LB)", "(X)", "(LT)"]
const KICK_KEY: String = "[F]"
const BUTTON_SIZE: int = 15
const MOUSE: Vector2 = Vector2(17.0, 23.0)
const MOUSE_COLOR: Color = Color(0.86, 0.82, 0.73)
const MOUSE_DARK: Color = Color(0.42, 0.38, 0.36)

var _combos: Array[WeaponCombo] = []
var _is_pad: bool = false
var _buttons: Array[PromptLine] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shows [param combos] with the buttons of a gamepad or a mouse. On a phone or a tablet the pictures are on the
## buttons themselves.
func show_combos(combos: Array[WeaponCombo], is_pad: bool) -> void:
	_combos = combos
	_is_pad = is_pad
	for button: PromptLine in _buttons:
		button.queue_free()
	_buttons.clear()
	var has_keys: bool = not is_pad and not TouchScreen.is_main()
	for row: int in combos.size():
		var kinds: PackedInt32Array = combos[row].buttons
		for index: int in kinds.size():
			if not is_pad and not (has_keys and kinds[index] == AttackBook.Kind.KICK):
				continue
			var button: PromptLine = PromptLine.new()
			button.font_size = BUTTON_SIZE
			button.alignment = HORIZONTAL_ALIGNMENT_CENTER
			button.text = PAD_BUTTONS[kinds[index]] if is_pad else KICK_KEY
			add_child(button)
			button.size = Vector2(_step(kinds), BUTTON_SIZE * 1.5)
			button.position = _place_in(kinds, row, index, BUTTON_LEFT) - button.size * 0.5
			_buttons.append(button)
	queue_redraw()


func _step(kinds: PackedInt32Array) -> float:
	return minf(size.x / maxf(kinds.size(), 1.0), WIDEST)


## Returns the place [param share] of the way through the room of a blow.
func _place_in(kinds: PackedInt32Array, row: int, index: int, share: float) -> Vector2:
	var step: float = _step(kinds)
	var left: float = (size.x - step * kinds.size()) * 0.5
	var down: float = 0.0 if _words_of(_combos[row]).is_empty() else WORDS_HIGH
	return Vector2(left + (index + share) * step, row * ROW + ICON_AT + down)


func _words_of(combo: WeaponCombo) -> String:
	return ComboSituation.WORDS[combo.situation]


func _draw() -> void:
	_draw_band()
	for row: int in _combos.size():
		_draw_combo(_combos[row], row)


func _draw_combo(combo: WeaponCombo, row: int) -> void:
	if combo.finisher != null:
		Ink.draw_text(
			self,
			Ink.TITLE_FONT,
			Vector2(size.x * 0.5, row * ROW + TITLE_AT),
			combo.finisher.title,
			TITLE_SIZE,
			Ink.CREAM,
			HORIZONTAL_ALIGNMENT_CENTER,
			8
		)
	var words: String = _words_of(combo)
	if not words.is_empty():
		Ink.draw_text(
			self,
			Ink.TEXT_FONT,
			Vector2(size.x * 0.5, row * ROW + WORDS_AT),
			words,
			WORDS_SIZE,
			WORDS_COLOR,
			HORIZONTAL_ALIGNMENT_CENTER
		)
	var has_buttons: bool = _is_pad or not TouchScreen.is_main()
	for index: int in combo.buttons.size():
		var kind: int = combo.buttons[index]
		var is_last: bool = index == combo.buttons.size() - 1
		var grown: float = ICON_SCALE * (LAST_SCALE if is_last else 1.0)
		draw_blow(self, kind, _place_in(combo.buttons, row, index, ICON_LEFT if has_buttons else ICON_ALONE), grown)
		if not is_last:
			_draw_arrow(_place_in(combo.buttons, row, index, NEXT_LEFT))
		if has_buttons and not _is_pad and kind != AttackBook.Kind.KICK:
			_draw_mouse(kind, _place_in(combo.buttons, row, index, BUTTON_LEFT))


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


## Draws the picture of the blow [param kind] on [param canvas], around [param place].
static func draw_blow(canvas: CanvasItem, kind: int, place: Vector2, grown: float) -> void:
	if kind == AttackBook.Kind.KICK or kind == AttackBook.Kind.BLOCK:
		var is_kick: bool = kind == AttackBook.Kind.KICK
		TouchIcons.draw(canvas, TouchIcons.Icon.KICK if is_kick else TouchIcons.Icon.BLOCK, place, grown)
		return
	var is_up: bool = kind == AttackBook.Kind.OVERHEAD
	if not AttackBook.is_heavy(kind):
		_draw_inked(canvas, STAB, STAB_SHADE, STEEL, STEEL_SHADE, place, Vector2.ONE * grown)
		return
	var turned: Vector2 = Vector2(grown, grown if is_up else -grown)
	_draw_inked(canvas, _swing(0.0), _swing(0.55), GARNET, GARNET_SHADE, place, turned)


## Returns a swing from above that ends in a point. [param inward] leaves out that share of its outer side.
static func _swing(inward: float) -> PackedVector2Array:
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


static func _draw_inked(
	canvas: CanvasItem, shape: PackedVector2Array, shade: PackedVector2Array, light: Color, dark: Color,
	place: Vector2, grown: Vector2
) -> void:
	var where: Transform2D = Transform2D(0.0, grown, 0.0, place)
	var whole: PackedVector2Array = where * shape
	canvas.draw_polyline(whole + PackedVector2Array([whole[0], whole[1]]), Ink.BLACK, INK, true)
	canvas.draw_colored_polygon(whole, light)
	canvas.draw_colored_polygon(where * shade, dark)


func _draw_arrow(place: Vector2) -> void:
	var line: PackedVector2Array = [
		place + Vector2(-3, -5), place + Vector2(3, 0), place + Vector2(-3, 5)
	]
	draw_polyline(line, Ink.FADED, 2.5, true)


## Draws a mouse with what [param kind] takes lit up: its left button, its right one for a block, or
## the wheel up or down.
func _draw_mouse(kind: int, place: Vector2) -> void:
	var half: Vector2 = MOUSE * 0.5
	var body: PackedVector2Array = [
		Vector2(-half.x + 4, -half.y), Vector2(half.x - 4, -half.y), Vector2(half.x, -half.y + 5),
		Vector2(half.x, half.y - 6), Vector2(half.x - 5, half.y), Vector2(-half.x + 5, half.y),
		Vector2(-half.x, half.y - 6), Vector2(-half.x, -half.y + 5),
	]
	var where: Transform2D = Transform2D(0.0, Vector2.ONE * BUTTON_SCALE, 0.0, place)
	var edge: PackedVector2Array = where * body
	var is_button: bool = not AttackBook.is_heavy(kind)
	draw_polyline(edge + PackedVector2Array([edge[0], edge[1]]), Ink.BLACK, 4.0, true)
	draw_colored_polygon(edge, MOUSE_COLOR if is_button else MOUSE_COLOR.darkened(0.12))
	if is_button:
		var side_of: float = -1.0 if kind == AttackBook.Kind.BLOCK else 1.0
		var button: PackedVector2Array = [
			Vector2((-half.x + 4) * side_of, -half.y), Vector2(0, -half.y), Vector2(0, -1),
			Vector2(-half.x * side_of, -1), Vector2(-half.x * side_of, -half.y + 5),
		]
		draw_colored_polygon(where * button, GARNET)
	draw_line(place + Vector2(-half.x, -1), place + Vector2(half.x, -1), Ink.BLACK, 1.5)
	draw_line(place + Vector2(0, -half.y), place + Vector2(0, -1), Ink.BLACK, 1.5)
	if is_button:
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
