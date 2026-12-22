class_name BodyZone
extends RefCounted
## A part of the body that can be hit, armored and lost: the head, the torso, or half a limb.
##
## [method all] lists them. Everything else refers to them by their place in that list.

enum Id {
	HEAD,
	TORSO,
	NEAR_UPPER_ARM,
	FAR_UPPER_ARM,
	NEAR_FOREARM,
	FAR_FOREARM,
	NEAR_THIGH,
	FAR_THIGH,
	NEAR_SHIN,
	FAR_SHIN,
}

const COUNT: int = 10
## The near arm carries the weapon and the far one the shield.
const WEAPON_ARM: Array[Id] = [Id.NEAR_UPPER_ARM, Id.NEAR_FOREARM]
const SHIELD_ARM: Array[Id] = [Id.FAR_UPPER_ARM, Id.FAR_FOREARM]
const LEGS: Array[Id] = [Id.NEAR_THIGH, Id.FAR_THIGH, Id.NEAR_SHIN, Id.FAR_SHIN]

static var _all: Array[BodyZone] = []

var id: Id
var label: String
## The bone it is on, and the ends of its middle line in the space of that bone.
var bone: StringName
var start: Vector2
var end: Vector2
## Half its thickness, in character pixels.
var radius: float
## The zone it hangs on, or -1.
var parent: int
## The rest of the limb, which is lost with it, or -1.
var next: int = -1
## Added to the distance from the aim when zones overlap: what is in front is hit first.
var depth: float


static func all() -> Array[BodyZone]:
	if _all.is_empty():
		_all = [
			_create(Id.HEAD, "Head", &"head", Vector2(0, 1), Vector2(0, -11), 6.5, Id.TORSO, 0.0),
			_create(Id.TORSO, "Torso", &"spine", Vector2(0, 2), Vector2(0, -22), 9.0, -1, 0.0),
			_arm(Id.NEAR_UPPER_ARM, "Weapon arm", &"upper_arm_front", 17.0, 4.8, -2.0),
			_arm(Id.FAR_UPPER_ARM, "Off arm", &"upper_arm_back", 17.0, 4.8, 4.0),
			_arm(Id.NEAR_FOREARM, "Weapon forearm", &"forearm_front", 17.0, 4.2, -2.0),
			_arm(Id.FAR_FOREARM, "Off forearm", &"forearm_back", 17.0, 4.2, 4.0),
			_arm(Id.NEAR_THIGH, "Near thigh", &"thigh_front", 24.0, 6.0, -1.0),
			_arm(Id.FAR_THIGH, "Far thigh", &"thigh_back", 24.0, 6.0, 3.0),
			_arm(Id.NEAR_SHIN, "Near shin", &"shin_front", 25.0, 5.0, -1.0),
			_arm(Id.FAR_SHIN, "Far shin", &"shin_back", 25.0, 5.0, 3.0),
		]
		for upper: Id in [Id.NEAR_UPPER_ARM, Id.FAR_UPPER_ARM, Id.NEAR_THIGH, Id.FAR_THIGH]:
			var lower: BodyZone = _all[upper + 2]
			lower.parent = upper
			_all[upper].next = lower.id
	return _all


static func is_leg(zone: int) -> bool:
	return zone >= Id.NEAR_THIGH


## Returns the zone and the rest of its limb.
func with_rest() -> Array[int]:
	var whole: Array[int] = [id]
	if next >= 0:
		whole.append(next)
	return whole


static func _arm(
	zone_id: Id, title: String, on: StringName, length: float, thickness: float, front: float
) -> BodyZone:
	var tip: Vector2 = Vector2(0.0, length)
	return _create(zone_id, title, on, Vector2.ZERO, tip, thickness, Id.TORSO, front)


static func _create(
	zone_id: Id,
	title: String,
	on: StringName,
	from: Vector2,
	to: Vector2,
	thickness: float,
	hangs_on: int,
	front: float
) -> BodyZone:
	var zone: BodyZone = BodyZone.new()
	zone.id = zone_id
	zone.label = title
	zone.bone = on
	zone.start = from
	zone.end = to
	zone.radius = thickness
	zone.parent = hangs_on
	zone.depth = front
	return zone
