class_name DamageMarks
extends RefCounted
## Draws what blows leave behind: cuts, stabs, bruises, scratches, dents, cracks and stumps.
##
## Everything is made of [PartDetail]s in the space of the bone that was hit, in the flat
## shapes the characters are drawn with, so the ink style shades it along
## with them.

const GORE: StringName = &"gore"
const GORE_DARK: StringName = &"gore_dark"
const GORE_LIGHT: StringName = &"gore_light"
const MARROW: StringName = &"marrow"
const SCAR: StringName = &"scar"
const GLINT: StringName = &"glint"
const COLORS: Dictionary[StringName, Color] = {
	GORE: Color(0.47, 0.05, 0.06),
	GORE_DARK: Color(0.17, 0.015, 0.03),
	GORE_LIGHT: Color(0.72, 0.13, 0.1),
	MARROW: Color(0.8, 0.74, 0.62),
	SCAR: Color(0.05, 0.047, 0.063),
	GLINT: Color(0.88, 0.89, 0.86),
}

## The colors of everything that bleeds.
const BLOODY: Array[StringName] = [GORE, GORE_DARK, GORE_LIGHT, MARROW]

## Where the mark is, which way the weapon went and which way is down, all in bone space.
var place: Vector2
var way: Vector2
var down: Vector2
## About half its length, in character pixels.
var size: float

var _details: Array[PartDetail] = []
var _dice: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(at: Vector2, toward: Vector2, gravity: Vector2, extent: float) -> void:
	place = at
	way = toward.normalized() if toward != Vector2.ZERO else Vector2.RIGHT
	down = gravity.normalized() if gravity != Vector2.ZERO else Vector2.DOWN
	size = extent
	_dice.randomize()


## An open cut along the way of the edge, soaked and running.
func cut() -> Array[PartDetail]:
	var side: Vector2 = way.orthogonal()
	_blob(place, size * 1.05, size * 0.5, GORE)
	_run_down(2 + int(size > 5.0), size * 1.5)
	var bow: Vector2 = side * _dice.randf_range(-0.2, 0.2) * size
	var ends: PackedVector2Array = [place - way * size * 1.15, place + bow, place + way * size * 1.2]
	_line(ends, maxf(size * 0.42, 1.5), GORE_DARK)
	_line(Transform2D(0.0, side * size * 0.16) * ends, maxf(size * 0.14, 0.6), GORE_LIGHT)
	return _details


## A small deep hole.
func stab() -> Array[PartDetail]:
	_blob(place, size * 0.8, size * 0.7, GORE)
	_run_down(3, size * 2.0)
	_blob(place, size * 0.36, size * 0.26, GORE_DARK)
	return _details


## Blood along a blade.
func smear() -> Array[PartDetail]:
	var side: Vector2 = way.orthogonal() * _dice.randf_range(-1.0, 1.0)
	_blob(place + side, size * _dice.randf_range(0.7, 1.5), 1.3, GORE)
	_blob(place + way * size * _dice.randf_range(-1.6, 1.6), size * 0.4, 0.9, GORE)
	return _details


func bruise() -> Array[PartDetail]:
	_blob(place, size * 1.0, size * 0.8, GORE_DARK, 0.4)
	_blob(place + way * size * 0.2, size * 0.5, size * 0.35, GORE, 0.55)
	return _details


## A bright scratch with a dark lip.
func scratch() -> Array[PartDetail]:
	var side: Vector2 = way.orthogonal()
	var ends: PackedVector2Array = [
		place - way * size, place + side * _dice.randf_range(-0.6, 0.6), place + way * size * 1.1
	]
	_line(ends, 1.3, SCAR)
	_line(Transform2D(0.0, side * 0.8) * ends, 0.6, GLINT)
	if _dice.randf() < 0.6:
		var shift: Vector2 = side * _dice.randf_range(1.6, 2.6) + way * size * 0.3
		var from: Vector2 = place - way * size * 0.4 + shift
		_line(PackedVector2Array([from, from + way * size * 0.45, from + way * size * 0.9]), 0.9, SCAR)
	return _details


## A dark hollow with light on its far rim.
func dent() -> Array[PartDetail]:
	_blob(place, size * 0.7, size * 0.6, SCAR, 0.7)
	var rim: PackedVector2Array = []
	for step: int in 5:
		rim.append(place - (-down).rotated(lerpf(-1.1, 1.1, step / 4.0)) * size * 0.75)
	_line(rim, 0.9, GLINT)
	_cracks(2, size * 0.9)
	return _details


## Cracks running out over a plate that is about to break.
func cracks() -> Array[PartDetail]:
	_cracks(4, size * 1.6)
	return _details


## The end of a limb that was cut through, facing along [member way].
func stump() -> Array[PartDetail]:
	_blob(place, size * 0.72, size * 0.6, GORE_LIGHT)
	_blob(place - way * size * 0.05, size * 0.5, size * 0.42, GORE_DARK)
	_blob(place + way * size * 0.1, size * 0.3, size * 0.26, MARROW)
	return _details


## Returns the outline of an uneven spot, [param along] and [param across] its way.
func spot(at: Vector2, along: float, across: float) -> PackedVector2Array:
	var points: PackedVector2Array = []
	for step: int in 9:
		var out: Vector2 = Vector2.from_angle(TAU * step / 9.0) * _dice.randf_range(0.72, 1.2)
		points.append(at + way * out.x * along + way.orthogonal() * out.y * across)
	return points


func _blob(
	at: Vector2, along: float, across: float, slot: StringName, opacity: float = 1.0
) -> void:
	var detail: PartDetail = PartDetail.new()
	detail.points = spot(at, along, across)
	detail.smoothing = 2
	detail.color_slot = slot
	detail.opacity = opacity
	_details.append(detail)


## A stroke that is [param width] wide in the middle and thins out to both ends, or only to the
## last one. It is drawn as an area, because those are kept inside the part they are on and
## strokes are not.
func _line(
	points: PackedVector2Array, width: float, slot: StringName, is_blunt: bool = false
) -> void:
	var there: PackedVector2Array = []
	var back: PackedVector2Array = []
	for index: int in points.size():
		var before: Vector2 = points[maxi(index - 1, 0)]
		var after: Vector2 = points[mini(index + 1, points.size() - 1)]
		var side: Vector2 = before.direction_to(after).orthogonal() * width * 0.5
		if index == points.size() - 1 or (index == 0 and not is_blunt):
			there.append(points[index])
			continue
		there.append(points[index] + side)
		back.append(points[index] - side)
	back.reverse()
	var detail: PartDetail = PartDetail.new()
	detail.points = there + back
	detail.smoothing = 0
	detail.color_slot = slot
	_details.append(detail)


## Blood running down from the wound.
func _run_down(count: int, length: float) -> void:
	for index: int in count:
		var from: Vector2 = place + way * _dice.randf_range(-0.7, 0.7) * size
		var bend: Vector2 = down.orthogonal() * _dice.randf_range(-0.6, 0.6)
		var reach: Vector2 = down * length * _dice.randf_range(0.6, 1.3)
		_line(PackedVector2Array([from, from + reach * 0.5 + bend, from + reach]), 1.7, GORE, true)


func _cracks(count: int, length: float) -> void:
	var turn: float = _dice.randf() * TAU
	for index: int in count:
		var angle: float = turn + TAU * (index + _dice.randf_range(-0.25, 0.25)) / count
		var points: PackedVector2Array = [place]
		for step: int in 3:
			angle += _dice.randf_range(-0.6, 0.6)
			points.append(points[-1] + Vector2.from_angle(angle) * length / 3.0)
		_line(points, 1.1, SCAR, true)
