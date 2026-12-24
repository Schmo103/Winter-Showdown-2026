class_name BodySize
extends RefCounted
## Measures how big a character is drawn: how wide its torso, arms and legs are, and how long its legs.
## 1 is an average fighter. [CombatRules] says what that does to their health and speed.

## The width of an average fighter at each of these zones, in character pixels, and how much each one
## counts.
const WIDTHS: Dictionary[BodyZone.Id, float] = {
	BodyZone.Id.TORSO: 20.5,
	BodyZone.Id.NEAR_UPPER_ARM: 8.3,
	BodyZone.Id.NEAR_FOREARM: 7.3,
	BodyZone.Id.NEAR_THIGH: 12.0,
	BodyZone.Id.NEAR_SHIN: 9.0,
}
const SHARES: Dictionary[BodyZone.Id, float] = {
	BodyZone.Id.TORSO: 0.4,
	BodyZone.Id.NEAR_UPPER_ARM: 0.15,
	BodyZone.Id.NEAR_FOREARM: 0.1,
	BodyZone.Id.NEAR_THIGH: 0.2,
	BodyZone.Id.NEAR_SHIN: 0.15,
}
const LEG_LENGTH: float = 48.5
## A zone drawn narrower than this share is hidden under a robe and says nothing.
const HIDDEN_BELOW: float = 0.5
const LIMITS: Vector2 = Vector2(0.75, 1.3)
const LINES: int = 8
const FAR: float = 100.0


## [param zone_parts] has the drawn parts of each zone, by its id.
static func measure(zone_parts: Array[Array], leg_length: float) -> float:
	var sum: float = 0.0
	var shares: float = 0.0
	for id: BodyZone.Id in WIDTHS:
		var width: float = _width_of(BodyZone.all()[id], zone_parts[id]) / WIDTHS[id]
		if width >= HIDDEN_BELOW:
			sum += width * SHARES[id]
			shares += SHARES[id]
	var bulk: float = sum / shares if shares > 0.0 else 1.0
	return clampf(bulk * leg_length / LEG_LENGTH, LIMITS.x, LIMITS.y)


## Returns how wide [param parts] are drawn together, on average along [param zone].
static func _width_of(zone: BodyZone, parts: Array) -> float:
	var shapes: Array[PackedVector2Array] = []
	for part: FilledPart in parts:
		var is_worn: bool = part is ClothPart or DamageableCharacter.NO_ARMOR_GROUPS.has(part.group)
		var shape: ShapePart = part as ShapePart
		if shape != null and shape.visible and not is_worn and shape.bone_name == zone.bone:
			shapes.append(shape.points)
	var sum: float = 0.0
	for index: int in LINES:
		var y: float = lerpf(zone.start.y, zone.end.y, (index + 0.53) / LINES)
		var line: PackedVector2Array = [Vector2(-FAR, y), Vector2(FAR, y)]
		var left: float = FAR
		var right: float = -FAR
		for shape: PackedVector2Array in shapes:
			for piece: PackedVector2Array in Geometry2D.intersect_polyline_with_polygon(line, shape):
				for point: Vector2 in piece:
					left = minf(left, point.x)
					right = maxf(right, point.x)
		sum += maxf(right - left, 0.0)
	return sum / LINES
