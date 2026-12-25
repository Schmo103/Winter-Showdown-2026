@tool
class_name FootingLayer
extends MotionLayer
## Sees to it that every step of an attack lands. Put it before the [LegIKLayer]. One of these belongs to
## one character.
##
## A step is drawn for the whole way of its attack. Near an opponent the body stops sooner, and the foot
## would hang in the air where the leg can't reach the ground. So a lifted foot steps as much shorter or
## further as the body does, and stays where it lands. If the leg is still too short for that place, the
## foot slides along the ground instead of leaving it.

## A foot this far up is in the middle of a step, in leg lengths.
const LIFTED: float = 0.012
## How quickly a step follows the way that the body really goes.
const ADAPTS: float = 40.0
## How quickly a step is forgotten in the next clip.
const FORGETS: float = 12.0
## How quickly the feet come down when a blow is held up in the middle of a leap, and how quickly that is
## over when it goes on.
const COMES_DOWN: float = 16.0
## Share of its length to which a leg stretches.
const STRETCHES: float = 0.975


class State:
	extends RefCounted
	var clip: ActionClip
	var time: float = 0.0
	## How far the feet came down while the clip stood still, from 0 to 1.
	var down: float = 0.0
	## Per foot, how much further back it is than drawn, in character pixels: in this clip and what is
	## left from the last one.
	var shorter: Dictionary[StringName, float] = {}
	var leftover: Dictionary[StringName, float] = {}


var near_foot: StringName
var far_foot: StringName


func create_state() -> RefCounted:
	return State.new()


func apply(pose: Pose, context: MotionContext, state: RefCounted) -> void:
	var memory: State = state as State
	var action: ActionPlayer = context.action
	if action.clip != memory.clip or action.time < memory.time:
		_start_over(memory)
	var is_held: bool = action.clip != null and action.clip == memory.clip and action.time == memory.time
	is_held = is_held and action.clip.strikes() and action.time >= action.clip.strike_from
	var wanted: float = 1.0 if is_held else 0.0
	memory.down = lerpf(memory.down, wanted, 1.0 - exp(-COMES_DOWN * context.delta))
	memory.clip = action.clip
	memory.time = action.time if action.clip != null else 0.0
	for foot: StringName in [near_foot, far_foot]:
		var left: float = memory.leftover.get(foot, 0.0) * exp(-FORGETS * context.delta)
		memory.leftover[foot] = left
		if not pose.foot_targets.has(foot):
			continue
		if action.clip != null and action.clip.uses_legs() and context.input.on_floor:
			_step(pose, context, foot, memory)
		else:
			pose.foot_targets[foot].ground_point.x -= left


func _start_over(memory: State) -> void:
	for foot: StringName in memory.shorter:
		memory.leftover[foot] = memory.leftover.get(foot, 0.0) + memory.shorter[foot]
	memory.shorter.clear()


func _step(pose: Pose, context: MotionContext, foot: StringName, memory: State) -> void:
	if _is_kicking(context.action, foot):
		return
	var target: Pose.FootTarget = pose.foot_targets[foot]
	var leg: float = context.leg_length
	var shorter: float = memory.shorter.get(foot, 0.0)
	if target.lift > LIFTED * leg:
		var drawn: float = context.action.frame.at(ActionFrame.TRAVEL_X)
		var missing: float = (drawn - context.action.moved.x) * leg / 100.0
		shorter = lerpf(shorter, missing, 1.0 - exp(-ADAPTS * context.delta))
	target.lift *= 1.0 - memory.down
	var weight_now: float = context.action.weight
	target.ground_point.x -= shorter * weight_now + memory.leftover[foot]
	var beyond: float = _out_of_reach(pose, context, foot, target)
	target.ground_point.x -= beyond
	if weight_now >= 1.0:
		shorter += beyond
	memory.shorter[foot] = shorter


## A foot that strikes goes where the blow does.
func _is_kicking(action: ActionPlayer, foot: StringName) -> bool:
	var striker: ActionClip.Striker = action.clip.strikes_with
	var is_striker: bool = (
		striker == ActionClip.Striker.NEAR_FOOT and foot == near_foot
		or striker == ActionClip.Striker.FAR_FOOT and foot == far_foot
	)
	return is_striker and action.time <= action.clip.strike_to


## Returns how much too far ahead [param target] is for the leg, below 0 if it is too far behind.
func _out_of_reach(
	pose: Pose, context: MotionContext, foot: StringName, target: Pose.FootTarget
) -> float:
	var ankle: BoneDefinition = context.rig.find_bone(foot)
	var shin: BoneDefinition = context.rig.find_bone(ankle.parent_name)
	if shin == null or shin.is_root():
		return 0.0
	var hip: Vector2 = RigKinematics.bone_transform(context.rig, pose, shin.parent_name).origin
	var toe_room: float = ankle.tip.length() * maxf(sin(target.pitch), 0.0)
	var down: float = target.ground_point.y - target.lift - toe_room - hip.y
	var reach: float = (shin.rest_position.length() + ankle.rest_position.length()) * STRETCHES
	if absf(down) >= reach:
		return 0.0
	var most: float = sqrt(reach * reach - down * down)
	var ahead: float = target.ground_point.x - hip.x
	return ahead - clampf(ahead, -most, most)
