class_name SwiftGround
extends BodyGround
## Keeps the pose out of the ground exactly as [BodyGround] does, but sees at once when a part of the
## body is nowhere near it. That is so for most parts of most fighters, most of the time.

## How far the outline of each bone of the trunk goes from its joint.
var _outline_reaches: Dictionary[StringName, float] = {}


func _init(character: DamageableCharacter) -> void:
	var seen: SwiftGroundProfile = SwiftGroundProfile.new()
	seen.character = character
	profile = seen


func setup(definition: CharacterDefinition, layer: ActionLayer, mask: int) -> void:
	super(definition, layer, mask)
	for bone_name: StringName in _outlines:
		var reach: float = 0.0
		for point: Vector2 in _outlines[bone_name]:
			reach = maxf(reach, point.length())
		_outline_reaches[bone_name] = reach


func _rest_trunk(pose: Pose, context: MotionContext, tipped: float) -> void:
	# A body that stands is only ever lifted.
	if tipped > 0.0 or _is_trunk_in_ground(pose, context):
		super(pose, context, tipped)


## Returns whether the trunk may be in the ground.
func _is_trunk_in_ground(pose: Pose, context: MotionContext) -> bool:
	var top: float = (profile as SwiftGroundProfile).top
	var bones: Dictionary[StringName, Transform2D] = RigKinematics.global_transforms(
		context.bones_parent_first, pose
	)
	for bone_name: StringName in _outline_reaches:
		if bones[bone_name].origin.y + _outline_reaches[bone_name] > top:
			return true
	return false


func _clear(limb: Limb, pose: Pose, context: MotionContext) -> bool:
	if limb == null:
		return false
	var top: float = (profile as SwiftGroundProfile).top
	var bone: Transform2D = RigKinematics.bone_transform(context.rig, pose, limb.bones[0])
	var joint: Vector2 = bone.origin
	var count: int = limb.bones.size()
	var parent_turn: float = 0.0
	var is_moved: bool = false
	# The pose changes on the way, but the limb is taken as it was before.
	var bones: Array[Transform2D] = [bone]
	for index: int in range(1, count):
		var next: BoneDefinition = context.rig.find_bone(limb.bones[index])
		bone *= Transform2D(
			next.rest_rotation + pose.rotations.get(next.name, 0.0),
			next.rest_position + pose.offsets.get(next.name, Vector2.ZERO)
		)
		bones.append(bone)
	for index: int in count:
		bone = bones[index]
		var bone_name: StringName = limb.bones[index]
		var is_joint: bool = index + 1 < count
		var drawn_end: Vector2 = limb.ends[index]
		if is_joint:
			drawn_end += pose.offsets.get(limb.bones[index + 1], Vector2.ZERO)
		drawn_end *= pose.scales.get(bone_name, Vector2.ONE)
		var arm: Vector2 = bone.basis_xform(drawn_end)
		var wanted: Vector2 = bone * drawn_end - joint if is_moved else arm
		if wanted.length() < 0.01:
			wanted = arm
		var length: float = arm.length()
		wanted = wanted.normalized() * length
		var lean: float = wanted.x / maxf(wanted.length(), 0.01)
		if absf(lean) > LEAN:
			limb.sides[index] = signf(lean)
		var radius: float = limb.radii[index]
		var room: float = 0.0
		if is_joint and radius > 0.0:
			room = maxf(radius - SINK, 0.0)
			radius = 0.0
		var found: Vector2 = wanted
		if joint.y + maxf(wanted.y, 0.0) + radius + room > top:
			found = _turn_out(joint, wanted, radius, limb.sides[index], room)
		var turn: float = arm.angle_to(found)
		if absf(turn) * length > 0.01:
			is_moved = true
		pose.add_rotation(bone_name, turn - parent_turn)
		parent_turn = turn
		joint += found
	return is_moved


func _shorten_item(pose: Pose, context: MotionContext) -> void:
	var bone_name: StringName = _item.bones[0]
	var item: Transform2D = RigKinematics.bone_transform(context.rig, pose, bone_name)
	var reach: float = (_item.ends[0] * pose.get_scale(bone_name)).length() + absf(_item.radii[0])
	if item.origin.y + reach > (profile as SwiftGroundProfile).top:
		super(pose, context)
