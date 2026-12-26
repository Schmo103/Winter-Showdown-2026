class_name SkeletonBody
extends FighterBody
## The body of a [Skeleton]: when it dies, the bones come apart.

const FALLS_APART: Array[BodyZone.Id] = [BodyZone.Id.HEAD, BodyZone.Id.NEAR_UPPER_ARM, BodyZone.Id.FAR_UPPER_ARM]
const FLIES: Vector2 = Vector2(70.0, -190.0)
const CHIPS: int = 14


func _die(push: Vector2, zone: int, point: Vector2) -> void:
	character.stop_action()
	for held: Array[BodyPart] in [character.take_weapon(), character.take_shield()]:
		LoosePiece.create(character, held, push * 0.4 + Vector2(0.0, -90.0), randf_range(-6.0, 6.0))
	for part: BodyZone.Id in FALLS_APART:
		if character.has_zone(part) and not character.is_cut_off(part):
			var way: Vector2 = Vector2(randf_range(-FLIES.x, FLIES.x), FLIES.y * randf_range(0.5, 1.1))
			LoosePiece.create(character, character.take_limb(part), push * 0.6 + way, randf_range(-9.0, 9.0))
	if _splatter != null:
		_splatter.chip(get_zone_place(BodyZone.Id.TORSO), push * 0.5 + Vector2(0.0, -140.0), CHIPS)
	super(push, zone, point)
