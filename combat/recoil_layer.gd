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
## A weapon too long to hang straight down stops this short of it, in radians.
const OFF_THE_GROUND: float = 0.3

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
		var turn: float = _stay_above_ground(pose, context, item)
		pose.held.angle += turn
		var angle: float = before + turn * 0.5
		moved += Vector2(cos(angle), -sin(angle)) * turn * HAND_FOLLOWS
	var arm: ArmSolver.Arm = ArmSolver.read(context, pose, forearm, item.rest_position)
	if arm == null:
		return
	var hand: Vector2 = arm.hand + moved
	if context.rig.find_bone(spine_bone) != null:
		pose.add_rotation(spine_bone, clampf(moved.x * LEAN, -LARGEST_LEAN, LARGEST_LEAN))
		arm = ArmSolver.read(context, pose, forearm, item.rest_position)
	ArmSolver.reach(context, pose, arm, hand)


## Returns how far the weapon turns without getting to the other side of the body through the ground. It
## would have to jump back from there.
func _stay_above_ground(pose: Pose, context: MotionContext, item: BoneDefinition) -> float:
	var arm: ArmSolver.Arm = ArmSolver.read(context, pose, forearm, item.rest_position)
	var length: float = item.tip.length() * cos(pose.held.tilt)
	if arm == null or arm.hand.y + length <= 0.0:
		return recoil.turn
	var from: float = wrapf(pose.held.angle, -PI, PI)
	var side: float = 1.0 if from >= 0.0 else -1.0
	var nearest: float = minf(from * side, OFF_THE_GROUND)
	return maxf(recoil.turn * side, nearest - from * side) * side
