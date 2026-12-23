@tool
class_name ChainLayer
extends MotionLayer
## Brings the weight of a flail in line with its haft while it strikes, so that it lands where the
## blow is aimed. Before and after that it swings freely.
##
## Put it right before the [WeaponChainLayer]. One of these belongs to one character.

## Share of the way to its line that the chain is brought in 1/60 of a second.
const PULL: float = 0.93
## Share of the wind-up after which that begins.
const FROM: float = 0.6

var item_bone: StringName
var chain: WeightedChain


func finish(pose: Pose, context: MotionContext, _state: RefCounted) -> void:
	var clip: ActionClip = context.action.clip
	if clip == null or not clip.strikes() or clip.strikes_with != ActionClip.Striker.WEAPON:
		return
	var time: float = context.action.time
	if chain == null or chain.points.size() < 2 or time > clip.strike_to:
		return
	var bones: Dictionary[StringName, Transform2D] = RigKinematics.global_transforms(
		context.bones_parent_first, pose
	)
	var way: Vector2 = context.rig_to_world.basis_xform(bones[item_bone].basis_xform(Vector2.DOWN))
	way = way.normalized()
	var ready: float = smoothstep(clip.strike_from * FROM, clip.strike_from, time)
	var share: float = 1.0 - pow(1.0 - PULL * ready, context.delta * 60.0)
	if context.delta <= DamageableCharacter.SHORT_STEP:
		# The pose of a moment ago is shown again, and the chain goes back along with it.
		share = PULL * ready
	# The end of the haft is where it will be in this tick.
	var tip: Vector2 = context.rig.find_bone(item_bone).tip
	var goal: Vector2 = context.rig_to_world * (bones[item_bone] * tip)
	# A chain that points at the viewer looks shorter, as the haft does.
	var seen: float = cos(pose.held.tilt) if pose.held != null else 1.0
	chain.points[0] = chain.points[0].lerp(goal, share)
	for index: int in range(1, chain.points.size()):
		goal += way * chain._lengths[index - 1] * seen
		var moved: Vector2 = (goal - chain.points[index]) * share
		chain.points[index] += moved
		# It comes along without getting faster, and loses the speed it had before.
		var before: Vector2 = chain._previous[index] + moved
		chain._previous[index] = before.lerp(chain.points[index], share)
