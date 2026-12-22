@tool
class_name RecoilLayer
extends MotionLayer
## Shows a [WeaponRecoil]: the weapon turns in the hand, the arm gives way, and the body leans
## with it. Put it right after the [ActionLayer]. One of these belongs to one character.

## Turn of the body for each character pixel the hand is pushed.
const LEAN: float = 0.014
const LARGEST_LEAN: float = 0.22
## How far a hand follows a weapon that turns, in character pixels per radian.
const HAND_FOLLOWS: float = 5.0

var recoil: WeaponRecoil
var spine_bone: StringName = &"spine"
var forearm: StringName
var item_bone: StringName


func apply(pose: Pose, context: MotionContext, _state: RefCounted) -> void:
	if recoil == null or recoil.is_at_rest():
		return
	var item: BoneDefinition = context.rig.find_bone(item_bone)
	if item == null:
		return
	var moved: Vector2 = recoil.shift
	if pose.held != null:
		var before: float = pose.held.angle
		pose.held.angle += recoil.turn
		var angle: float = before + recoil.turn * 0.5
		moved += Vector2(cos(angle), -sin(angle)) * recoil.turn * HAND_FOLLOWS
	var arm: ArmSolver.Arm = ArmSolver.read(context, pose, forearm, item.rest_position)
	if arm == null:
		return
	var hand: Vector2 = arm.hand + moved
	if context.rig.find_bone(spine_bone) != null:
		pose.add_rotation(spine_bone, clampf(moved.x * LEAN, -LARGEST_LEAN, LARGEST_LEAN))
		arm = ArmSolver.read(context, pose, forearm, item.rest_position)
	ArmSolver.reach(context, pose, arm, hand)
