class_name WeaponContact
extends RefCounted
## The first moment of a tick at which a weapon touches something hard.

## The hand and the lowest part of the weapon, up to this share of its length, stop nothing.
const FROM_GRIP: float = 0.22

## Share of the tick's way, from 0 to 1.
var share: float
## The weapon at that moment, from grip to tip.
var blade: PackedVector2Array
var point: Vector2
## Way the surface faces there.
var normal: Vector2
## Whether it is the outer edge of the weapon's head that touches, and not the line to its tip.
var is_edge: bool = false


## Returns where the weapon, going from [param from] to [param to] in [param steps], first
## comes within [param room] of [param line], or null.
static func find(
	from: PackedVector2Array,
	to: PackedVector2Array,
	line: PackedVector2Array,
	room: float,
	steps: int
) -> WeaponContact:
	var apart: Vector2 = Vector2.ZERO
	for step: int in steps + 1:
		var blade: PackedVector2Array = BlowFinder.between(from, to, float(step) / steps)
		var near: PackedVector2Array = Geometry2D.get_closest_points_between_segments(
			blade[0].lerp(blade[1], FROM_GRIP), blade[1], line[0], line[1]
		)
		var gap: Vector2 = near[0] - near[1]
		if gap.length() > room:
			apart = gap
			continue
		var contact: WeaponContact = WeaponContact.new()
		contact.share = float(step) / steps
		contact.blade = blade
		contact.point = near[1]
		if apart == Vector2.ZERO:
			# It began this close already. The side the grip is on is the outside.
			apart = (line[1] - line[0]).orthogonal()
			apart *= signf(apart.dot(blade[0] - near[1]))
		contact.normal = apart.normalized()
		return contact
	return null
