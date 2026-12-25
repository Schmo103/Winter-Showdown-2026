class_name BodyFigure
extends Control
## A small figure that shows how a body is doing: steel where there is armor, which cracks and falls
## off, red where the flesh is cut, and nothing where a limb is gone.

const FIGURE_SIZE: Vector2 = Vector2(46.0, 82.0)
## The parts of the body are cut out of these, as if they were cloth.
const STEEL_PLATE: Texture2D = preload("res://ui/pictures/figure_steel.png")
const SKIN_PLATE: Texture2D = preload("res://ui/pictures/figure_skin.png")
const HURT: Color = Color(1.15, 0.24, 0.2)
const WORN: Color = Color(0.5, 0.5, 0.56)
const STEEL: Color = Color(0.66, 0.73, 0.82)
const WORN_STEEL: Color = Color(0.36, 0.38, 0.44)
const IN_SHADE: Color = Color(0.5, 0.48, 0.58)
const WOOD: Color = Color(0.56, 0.4, 0.26)
const GONE: Color = Color(0.05, 0.045, 0.063, 0.45)
const LINE: float = 2.4
## Below these shares of its strength armor gets its first and its second crack.
const CRACKS_AT: Vector2 = Vector2(0.8, 0.4)
## The outline of each zone, in the order of [enum BodyZone.Id]. The weapon arm is on the right.
static var _shapes: Array[PackedVector2Array] = [
	PackedVector2Array([
		Vector2(18, 3), Vector2(23, 1), Vector2(28, 3), Vector2(30, 9), Vector2(27, 16),
		Vector2(23, 18), Vector2(19, 16), Vector2(16, 9),
	]),
	PackedVector2Array([
		Vector2(14, 20), Vector2(32, 20), Vector2(32, 31), Vector2(30, 44), Vector2(16, 44),
		Vector2(14, 31),
	]),
	PackedVector2Array([
		Vector2(33, 20), Vector2(38, 23), Vector2(41, 34), Vector2(36, 36), Vector2(33, 29),
	]),
	PackedVector2Array([
		Vector2(13, 20), Vector2(8, 23), Vector2(5, 34), Vector2(10, 36), Vector2(13, 29),
	]),
	PackedVector2Array([
		Vector2(36, 37), Vector2(41, 35), Vector2(44, 47), Vector2(42, 52), Vector2(38, 51),
	]),
	PackedVector2Array([
		Vector2(10, 37), Vector2(5, 35), Vector2(2, 47), Vector2(4, 52), Vector2(8, 51),
	]),
	PackedVector2Array([
		Vector2(23.8, 45), Vector2(30, 45), Vector2(32, 60), Vector2(25, 61),
	]),
	PackedVector2Array([
		Vector2(22.2, 45), Vector2(16, 45), Vector2(14, 60), Vector2(21, 61),
	]),
	PackedVector2Array([
		Vector2(25.4, 62), Vector2(31.6, 61), Vector2(31, 75), Vector2(35, 79), Vector2(26.4, 79),
	]),
	PackedVector2Array([
		Vector2(20.6, 62), Vector2(14.4, 61), Vector2(15, 75), Vector2(11, 79), Vector2(19.6, 79),
	]),
]
const SHIELD_CENTER: Vector2 = Vector2(5.5, 43.0)
const SHIELD_RADIUS: float = 9.0

var body: FighterBody

## What was drawn last, one number for each zone and one for the shield and the blood.
var _drawn: PackedInt32Array = []
var _seen: int = 0


func _init() -> void:
	custom_minimum_size = FIGURE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shows a whole body that wears armor in each zone where [param armor] is more than 0. It stays like that
## while there is no [member body].
func show_whole(armor: PackedFloat32Array, has_shield: bool) -> void:
	_drawn.clear()
	for strength: float in armor:
		_drawn.append(300 if strength > 0.0 else 0)
	_drawn.append(10 if has_shield else 0)
	_drawn.append(0)
	queue_redraw()


func _process(_delta: float) -> void:
	# A few looks per second are enough for this.
	_seen += 1
	if _seen % 6 != 0 or body == null or body.vitals == null:
		return
	var now: PackedInt32Array = _read()
	if now != _drawn:
		_drawn = now
		queue_redraw()


## Returns how each zone is: -1 for gone, 0 to 100 for how badly it is cut, and 200 and more for the
## armor it has left.
func _read() -> PackedInt32Array:
	var vitals: Vitals = body.vitals
	var states: PackedInt32Array = []
	for zone: int in BodyZone.COUNT:
		var full: float = body.character.armor_strengths[zone]
		if not vitals.has(zone):
			states.append(-1)
		elif full > 0.0 and vitals.armor[zone] > 0.0:
			states.append(200 + ceili(vitals.armor[zone] / full * 20.0) * 5)
		else:
			var strength: float = maxf(body.rules.limb_strengths[zone], 1.0)
			states.append(roundi(clampf(vitals.cuts[zone] / strength, 0.0, 1.0) * 10.0) * 10)
	states.append(ceili(clampf(vitals.shield / maxf(body.rules.shield_strength, 1.0), 0.0, 1.0) * 10.0))
	states.append(int(vitals.bleeding > 0.0 and not vitals.is_dead()))
	return states


func _draw() -> void:
	if _drawn.is_empty():
		return
	for zone: int in BodyZone.COUNT:
		var shape: PackedVector2Array = _shapes[zone]
		var edge: PackedVector2Array = shape + PackedVector2Array([shape[0]])
		var state: int = _drawn[zone]
		if state < 0:
			draw_polyline(edge, GONE, 1.5, true)
			continue
		draw_polyline(edge, Ink.BLACK, LINE * 2.0, true)
		var is_steel: bool = state >= 200
		var tint: Color = Color.WHITE.lerp(HURT, state / 100.0)
		if is_steel:
			tint = WORN.lerp(Color.WHITE, (state - 200) / 100.0)
		var plate: Texture2D = STEEL_PLATE if is_steel else SKIN_PLATE
		_draw_cut(shape, plate, tint)
		_draw_shade(shape, plate, tint * IN_SHADE)
		if state >= 200:
			_draw_cracks(shape, (state - 200) / 100.0)
	if _drawn[BodyZone.COUNT] > 0:
		_draw_shield(_drawn[BodyZone.COUNT] / 10.0)
	if _drawn[BodyZone.COUNT + 1] > 0:
		_draw_drop(Vector2(40.0, 66.0))
		_draw_drop(Vector2(45.0, 75.0))


func _draw_cut(shape: PackedVector2Array, plate: Texture2D, tint: Color) -> void:
	var places: PackedVector2Array = []
	for point: Vector2 in shape:
		places.append(point / FIGURE_SIZE)
	draw_colored_polygon(shape, tint, places, plate)


## The light comes from the upper right, like on the fighters, so the left side is dark.
func _draw_shade(shape: PackedVector2Array, plate: Texture2D, tint: Color) -> void:
	var box: Rect2 = Rect2(shape[0], Vector2.ZERO)
	for point: Vector2 in shape:
		box = box.expand(point)
	var x: float = box.position.x + box.size.x * 0.42
	var half: PackedVector2Array = [
		Vector2(box.position.x - 1.0, box.position.y - 1.0),
		Vector2(x - 1.5, box.position.y - 1.0),
		Vector2(x + 1.5, box.get_center().y),
		Vector2(x - 0.5, box.end.y + 1.0),
		Vector2(box.position.x - 1.0, box.end.y + 1.0),
	]
	for piece: PackedVector2Array in Geometry2D.intersect_polygons(shape, half):
		if piece.size() >= 3:
			_draw_cut(piece, plate, tint)


func _draw_cracks(shape: PackedVector2Array, left: float) -> void:
	var middle: Vector2 = Vector2.ZERO
	for point: Vector2 in shape:
		middle += point / shape.size()
	if left < CRACKS_AT.x:
		var from: Vector2 = shape[1].lerp(shape[2], 0.4)
		var bend: Vector2 = from.lerp(middle, 0.6) + Vector2(1.5, 1.5)
		draw_polyline([from, bend, middle + Vector2(-1.0, 2.0)], Ink.BLACK, 1.3, true)
	if left < CRACKS_AT.y:
		var last: Vector2 = shape[-1].lerp(shape[-2], 0.4)
		draw_polyline([last, last.lerp(middle, 0.6) + Vector2(1.0, -2.0), middle], Ink.BLACK, 1.3, true)


func _draw_shield(left: float) -> void:
	draw_circle(SHIELD_CENTER, SHIELD_RADIUS + 2.0, Ink.BLACK, true, -1.0, true)
	draw_circle(SHIELD_CENTER, SHIELD_RADIUS, WORN_STEEL.lerp(STEEL, left), true, -1.0, true)
	draw_circle(SHIELD_CENTER, SHIELD_RADIUS - 2.5, WOOD.darkened(0.5 * (1.0 - left)), true, -1.0, true)
	draw_circle(SHIELD_CENTER, 2.6, STEEL, true, -1.0, true)
	if left < CRACKS_AT.x:
		draw_polyline(
			[SHIELD_CENTER + Vector2(5, -7), SHIELD_CENTER + Vector2(2, -3), SHIELD_CENTER + Vector2(4, 1)],
			Ink.BLACK, 1.4, true
		)
	if left < CRACKS_AT.y:
		draw_polyline(
			[SHIELD_CENTER + Vector2(-7, 4), SHIELD_CENTER + Vector2(-3, 2), SHIELD_CENTER + Vector2(-1, 8)],
			Ink.BLACK, 1.4, true
		)


func _draw_drop(place: Vector2) -> void:
	var drop: PackedVector2Array = [
		Vector2(0, -6), Vector2(3, 0), Vector2(2, 3), Vector2(0, 4), Vector2(-2, 3), Vector2(-3, 0)
	]
	for index: int in drop.size():
		drop[index] += place
	draw_polyline(drop + PackedVector2Array([drop[0]]), Ink.BLACK, 3.0, true)
	draw_colored_polygon(drop, Color(0.85, 0.12, 0.1))
