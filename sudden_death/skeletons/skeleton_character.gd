@tool
class_name SkeletonCharacter
extends CrowdCharacter
## The drawing of a [Skeleton]. Where a bone came off there is a clean break.


func _create_stump(bone: StringName, place: Vector2, zone: BodyZone, end: float, depth: int) -> ShapePart:
	var stump: ShapePart = super(bone, place, zone, end, depth)
	stump.color_slot = &"old_bone_shade"
	stump.details = []
	return stump
