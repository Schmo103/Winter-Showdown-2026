class_name WeaponShape
extends RefCounted
## What of a weapon hits, read from how it is drawn: how far it goes from the hand, and what
## sticks out to the side of it, such as the edge of an axe or the blade of a scythe.
##
## Everything is in the space of the weapon's bone, where the hand is at 0 and the weapon goes
## along y.

## A head that is wider than this to one side hits with that side too.
const WIDE: float = 7.0
## Nothing nearer to the hand than this is part of the head.
const HEAD_FROM: float = 10.0
## Share of the width that still belongs to the outer edge.
const EDGE: float = 0.7
## A mace that is drawn with a blade is a cleaver.
const BLUNT: StringName = &"mace"
const CLEAVER: StringName = &"cleaver"

var tip: Vector2 = Vector2.ZERO
## From one end of the outer edge to the other. Empty if the weapon is straight.
var edge: PackedVector2Array = []


## Returns the shape of the weapon that [param definition] has on [param bone].
static func read(definition: CharacterDefinition, bone: StringName) -> WeaponShape:
	var shape: WeaponShape = WeaponShape.new()
	var points: PackedVector2Array = []
	for part: BodyPart in definition.parts:
		if part is ShapePart and part.bone_name == bone and part.visible:
			var place: Transform2D = Transform2D(part.rotation, part.offset)
			points.append_array(place * (part as ShapePart).points)
	var widest: Vector2 = Vector2.ZERO
	for point: Vector2 in points:
		if point.y > shape.tip.y:
			shape.tip = Vector2(0.0, point.y)
		if point.y > HEAD_FROM and absf(point.x) > absf(widest.x):
			widest = point
	if absf(widest.x) < WIDE:
		return shape
	var low: Vector2 = widest
	var high: Vector2 = widest
	for point: Vector2 in points:
		if point.y > HEAD_FROM and point.x * signf(widest.x) > absf(widest.x) * EDGE:
			low = point if point.y < low.y else low
			high = point if point.y > high.y else high
	shape.edge = PackedVector2Array([low, high])
	return shape


## Returns the name that the weapon of [param definition] is listed by.
static func name_of(definition: CharacterDefinition) -> StringName:
	if definition.weapon == null:
		return &""
	var file: StringName = definition.weapon.resource_path.get_file().get_basename()
	if file != BLUNT:
		return file
	var has_blade: bool = definition.parts.any(
		func(part: BodyPart) -> bool:
			return part != null and part.group == &"weapon" and part.resource_name == "Blade"
	)
	return CLEAVER if has_blade else file
