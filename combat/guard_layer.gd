@tool
class_name GuardLayer
extends MotionLayer
## Brings what a block is held with to the blow it stops, so that both touch where the blow ends.
##
## The hand carries the weapon or the shield over. If the arm is too short for that, the weapon
## turns the rest of the way. A character has two of these: one after the [AimLayer] for the weapon
## and bare arms, and one after the [ShieldLayer].

## The part of a weapon that stops blows, as shares of its length.
const STOPS_FROM: float = 0.42
const STOPS_TO: float = 0.88
## How far from the middle of a shield a blow is stopped, as a share of its half height.
const SHIELD_SPAN: float = 0.6
## How far the body goes along to a blow that a short weapon does not get to, in leg lengths.
const FURTHEST_BEND: float = 0.3
## The same for bare arms.
const FURTHEST_CROUCH: float = 0.55
## Smallest angle between the guarding weapon and the one it stops, in radians.
const LEAST_CROSSING: float = 0.8
## How often a bare arm looks for its place. It turns as it goes, so once is not enough.
const TRIES: int = 3

var meeting: GuardMeeting
var with_shield: bool = false
var definition: CharacterDefinition
var near_forearm: StringName
var far_forearm: StringName
var item_bone: StringName
var shield_bone: StringName
## Half the width and height of the shield, in character pixels.
var shield_size: Vector2 = Vector2.ZERO


## Returns whether there is a blow to go to.
func is_needed(context: MotionContext) -> bool:
	var clip: ActionClip = context.action.clip
	if clip == null or clip.kind != ActionClip.Kind.DEFENSE or clip.moves_shield != with_shield:
		return false
	return meeting != null and meeting.strength > 0.0


func apply(pose: Pose, context: MotionContext, _state: RefCounted) -> void:
	if not is_needed(context):
		return
	var amount: float = smoothstep(0.0, 1.0, meeting.strength)
	var place: Vector2 = context.rig_to_world.affine_inverse() * meeting.place
	if with_shield:
		_bring_shield(pose, context, place, amount)
	elif AttackBook.is_bare(definition):
		_bring_arm(pose, context, place, amount)
	else:
		_bring_weapon(pose, context, place, amount)


func _bring_weapon(pose: Pose, context: MotionContext, place: Vector2, amount: float) -> void:
	var item: BoneDefinition = context.rig.find_bone(item_bone)
	if item == null or pose.held == null:
		return
	var arm: ArmSolver.Arm = ArmSolver.read(context, pose, near_forearm, item.rest_position)
	if arm == null:
		return
	var coming: Vector2 = context.rig_to_world.basis_xform_inv(meeting.way)
	pose.held.angle += _turn_across(pose.held.angle, coming) * amount
	var way: Vector2 = HeldItemLayer.direction_at(pose.held.angle)
	var length: float = item.tip.length() * cos(pose.held.tilt)
	var from: float = length * STOPS_FROM + pose.held.slide
	var to: float = length * STOPS_TO + pose.held.slide
	var left: Vector2 = place - arm.shoulder
	var missing: float = minf(
		left.length() - arm.length() - to, context.leg_length * FURTHEST_BEND
	)
	if missing > 0.0:
		# A short weapon does not get there from where the body is, so that goes along.
		var bend: Vector2 = left.normalized() * missing * amount
		pose.offsets[&"hips"] = pose.get_offset(&"hips") + bend
		arm = ArmSolver.read(context, pose, near_forearm, item.rest_position)
	var near: Vector2 = Geometry2D.get_closest_point_to_segment(
		place, arm.hand + way * from, arm.hand + way * to
	)
	ArmSolver.reach(context, pose, arm, arm.hand + (place - near) * amount)
	arm = ArmSolver.read(context, pose, near_forearm, item.rest_position)
	left = place - arm.hand
	if left.length() > 1.0:
		var off: float = angle_difference(pose.held.angle, atan2(left.x, left.y))
		near = Geometry2D.get_closest_point_to_segment(place, arm.hand + way * from, arm.hand + way * to)
		if near.distance_to(place) > 1.0:
			pose.held.angle += off * amount


## Returns how far to turn a weapon at [param angle] so that it lies across one that points
## [param coming], and not along it.
func _turn_across(angle: float, coming: Vector2) -> float:
	var off: float = wrapf(angle - atan2(coming.x, coming.y), -PI * 0.5, PI * 0.5)
	if absf(off) >= LEAST_CROSSING:
		return 0.0
	# Its tip goes up, if both ways are as near.
	var side: float = signf(off) if absf(off) > 0.1 else signf(sin(angle))
	return side * LEAST_CROSSING - off


func _bring_arm(pose: Pose, context: MotionContext, place: Vector2, amount: float) -> void:
	var forearm: StringName = far_forearm if AttackBook.uses_off_arm(definition) else near_forearm
	for step: int in TRIES:
		var arm: ArmSolver.Arm = ArmSolver.read(context, pose, forearm)
		if arm == null:
			return
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(place, arm.elbow, arm.hand)
		ArmSolver.reach(context, pose, arm, arm.hand + (place - near) * amount)
	var there: ArmSolver.Arm = ArmSolver.read(context, pose, forearm)
	var missing: Vector2 = (
		place - Geometry2D.get_closest_point_to_segment(place, there.elbow, there.hand)
	)
	# Arms are short, so the body goes along.
	var bend: Vector2 = missing.limit_length(context.leg_length * FURTHEST_CROUCH) * amount
	pose.offsets[&"hips"] = pose.get_offset(&"hips") + bend


## The front of the shield goes to [param place].
func _bring_shield(pose: Pose, context: MotionContext, place: Vector2, amount: float) -> void:
	var arm: ArmSolver.Arm = ArmSolver.read(context, pose, far_forearm)
	if arm == null or pose.shield == null:
		return
	var bones: Dictionary[StringName, Transform2D] = RigKinematics.global_transforms(
		context.bones_parent_first, pose
	)
	var middle: Vector2 = bones[shield_bone].origin
	var half: float = shield_size.x * maxf(sin(pose.shield.turn), ShieldLayer.THINNEST)
	var up: Vector2 = Vector2.UP.rotated(pose.shield.angle) * shield_size.y * SHIELD_SPAN
	var front: Vector2 = middle + Vector2.RIGHT.rotated(pose.shield.angle) * half
	var near: Vector2 = Geometry2D.get_closest_point_to_segment(place, front - up, front + up)
	ArmSolver.reach(context, pose, arm, arm.hand + (place - near) * amount)
