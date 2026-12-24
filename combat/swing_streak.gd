class_name SwingStreak
extends Node2D
## The streak that a blow leaves in the air: a crescent behind a swing, and a long narrow spindle
## behind a stab. It is widest at the weapon and ends in a point, so it shows which way the blow
## goes, and it is gone soon after the weapon is there. Only for show.

const LIFETIME: float = 0.12
## Points drawn for each tick of movement.
const STEPS: int = 5
const SMOOTHINGS: int = 5
## Marks for each tick in a wide swing.
const FILLS: int = 5
## How wide a crescent is where it is widest, as a share of the weapon's length, and how far along
## that is.
const DEEPEST: float = 0.42
const WIDEST_AT: float = 0.62
## The bright edge of it, as a share of that.
const EDGE: float = 0.3
## Half the width of the spindle of a stab, in pixels, and of its bright middle.
const STAB_WIDTH: float = 3.6
const STAB_CORE: float = 1.0
## Thin lines beside it: how far along each ends, and how far to the side it is, in pixels.
const STAB_LINES: Array[Vector2] = [Vector2(0.7, -6.5), Vector2(0.52, 7.5)]
const SHORTEST_STAB: float = 12.0
const SOFT: Color = Color(0.74, 0.84, 0.93, 0.42)
const BRIGHT: Color = Color(1.0, 0.99, 0.95, 0.95)


## Where the weapon was at one moment, in world space.
class Mark:
	extends RefCounted
	var grip: Vector2
	var tip: Vector2
	var age: float = 0.0


var is_stab: bool = false
## Whether the streak follows the true arc of a weapon that turns far in every tick.
var is_wide: bool = false

var _marks: Array[Mark] = []
var _path: PackedVector2Array = []


func _init() -> void:
	top_level = true
	z_index = 1
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## Forgets the last blow.
func clear() -> void:
	_marks.clear()
	queue_redraw()


## Tells the streak where the weapon is now. It grows while [param is_on].
func follow(line: PackedVector2Array, is_on: bool, delta: float) -> void:
	if _marks.is_empty() and not is_on:
		return
	global_transform = Transform2D.IDENTITY
	for mark: Mark in _marks:
		mark.age += delta
	while not _marks.is_empty() and _marks[0].age > LIFETIME:
		_marks.pop_front()
	if is_on and line.size() == 2:
		var mark: Mark = Mark.new()
		mark.grip = line[0]
		mark.tip = line[1]
		if is_wide and not _marks.is_empty():
			_fill_in(_marks[-1], mark, delta)
		_marks.append(mark)
	queue_redraw()


## Adds where the weapon was between [param from] and [param to].
func _fill_in(from: Mark, to: Mark, delta: float) -> void:
	for step: int in range(1, FILLS):
		var share: float = float(step) / FILLS
		var line: PackedVector2Array = BlowFinder.between(
			PackedVector2Array([from.grip, from.tip]), PackedVector2Array([to.grip, to.tip]), share
		)
		var mark: Mark = Mark.new()
		mark.grip = line[0]
		mark.tip = line[1]
		mark.age = delta * (1.0 - share)
		_marks.append(mark)


func _draw() -> void:
	if _marks.size() < 2:
		return
	if is_stab:
		_draw_stab()
	else:
		_draw_swing()


func _draw_swing() -> void:
	_smooth()
	var outer: PackedVector2Array = []
	var life: PackedFloat32Array = []
	var longest: float = 0.0
	for mark: Mark in _marks:
		longest = maxf(longest, mark.grip.distance_to(mark.tip))
	for index: int in _marks.size() - 1:
		for step: int in STEPS + (1 if index == _marks.size() - 2 else 0):
			var share: float = float(step) / STEPS
			outer.append(_curve(index, share))
			life.append(1.0 - lerpf(_marks[index].age, _marks[index + 1].age, share) / LIFETIME)
	var count: int = outer.size()
	var inner: PackedVector2Array = []
	var core: PackedVector2Array = []
	for index: int in count:
		var way: Vector2 = outer[mini(index + 1, count - 1)] - outer[maxi(index - 1, 0)]
		var side: Vector2 = way.normalized().orthogonal()
		if side.dot(_marks[-1].grip - outer[count / 2]) < 0.0:
			side = -side
		var width: float = longest * _width(float(index) / (count - 1), life[index])
		inner.append(outer[index] + side * width)
		core.append(outer[index] + side * width * EDGE)
	for index: int in range(1, count):
		_draw_piece(outer, inner, index, SOFT, life)
		_draw_piece(outer, core, index, BRIGHT, life)


## A crescent: a point at the tail, widest near the weapon and narrower again where that is.
func _width(along: float, life: float) -> float:
	var shape: float = pow(along, 1.3) * lerpf(1.0, 0.45, smoothstep(WIDEST_AT, 1.0, along))
	return DEEPEST * shape * clampf(life * 1.3, 0.0, 1.0)


func _draw_piece(
	outer: PackedVector2Array,
	inner: PackedVector2Array,
	index: int,
	color: Color,
	life: PackedFloat32Array
) -> void:
	var corners: PackedVector2Array = [
		outer[index - 1], outer[index], inner[index], inner[index - 1]
	]
	if Geometry2D.triangulate_polygon(corners).is_empty():
		return
	var before: Color = Color(color, color.a * clampf(life[index - 1], 0.0, 1.0))
	var after: Color = Color(color, color.a * clampf(life[index], 0.0, 1.0))
	draw_polygon(corners, [before, after, Color(after, 0.0), Color(before, 0.0)])


## Evens out the path, so that it is one arc even where the arm and the weapon turn at different times.
func _smooth() -> void:
	_path = PackedVector2Array()
	for mark: Mark in _marks:
		_path.append(mark.tip)
	for time: int in SMOOTHINGS:
		var before: PackedVector2Array = _path.duplicate()
		for index: int in range(1, _path.size() - 1):
			_path[index] = before[index].lerp((before[index - 1] + before[index + 1]) * 0.5, 0.6)


## A smooth line through the path.
func _curve(index: int, share: float) -> Vector2:
	var last: int = _path.size() - 1
	return _path[index].cubic_interpolate(
		_path[index + 1], _path[maxi(index - 1, 0)], _path[mini(index + 2, last)], share
	)


func _draw_stab() -> void:
	var from: Vector2 = _marks[0].tip
	var to: Vector2 = _marks[-1].tip
	var way: Vector2 = to - from
	if way.length() < SHORTEST_STAB:
		return
	var ahead: Vector2 = way.normalized()
	var side: Vector2 = ahead.orthogonal()
	var left: float = clampf(1.0 - _marks[-1].age / LIFETIME, 0.0, 1.0)
	_draw_spindle(from, to + ahead * 5.0, side * STAB_WIDTH * left, Color(SOFT, SOFT.a * left))
	_draw_spindle(from.lerp(to, 0.15), to, side * STAB_CORE * left, Color(BRIGHT, 0.8 * left))
	for line: Vector2 in STAB_LINES:
		var off: Vector2 = side * line.y * (1.0 + 0.5 * (1.0 - left))
		var near: Vector2 = from.lerp(to, line.x) + off
		_draw_spindle(near - way * 0.45, near, side * 0.55, Color(BRIGHT, 0.55 * left))


## Pointed at both ends, clear at the tail.
func _draw_spindle(from: Vector2, to: Vector2, side: Vector2, color: Color) -> void:
	var widest: Vector2 = from.lerp(to, 0.6)
	draw_polygon(
		PackedVector2Array([from, widest + side, to, widest - side]),
		PackedColorArray([Color(color, 0.0), color, Color(color, color.a * 0.6), color])
	)
