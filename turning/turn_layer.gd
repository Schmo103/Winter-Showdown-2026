@tool
class_name TurnLayer
extends MotionLayer
## Makes a character that turns around at once do it in one flowing motion.
##
## The addon mirrors the whole drawing on one frame. This layer lets the head and body do that, so
## they never get thin, but takes the arms, shoulders, weapon and feet from where they were on
## the screen to where they belong now. The torso swings along, the knees give a little and
## the feet step around. Only the drawing changes: the body and its attacks turn at once.
##
## Put it after [ActionLayer] and before [LegIKLayer].


class State:
	extends RefCounted
	## Seconds since the last turn.
	var time: float = INF
	## The numbers that describe the pose of the last frame, and how far they were from where
	## they belong when the turn started.
	var last: Dictionary[StringName, float] = {}
	var gap: Dictionary[StringName, float] = {}
	## Share of the turn that shows while a clip fades out, or until the next one is there.
	var free: float = 0.0


## Time in which a clip that starts during a turn takes over, in seconds.
const TAKE_OVER_TIME: float = 0.06

## How long a turn takes to settle.
@export_range(0.05, 0.6, 0.01, "suffix:s") var duration: float = 0.2
## How far the knees give in the middle of a turn, in hundredths of a leg length.
@export var dip: float = 5.0
## How high the feet are lifted while they step around, in hundredths of a leg length.
@export var step_height: float = 9.0
## How far the torso leans into the turn, in radians.
@export var lean: float = 0.12
## How much a weapon points at the viewer as it swings past the front of the body, in radians.
@export var weapon_tilt: float = 1.1
## Share of the turn after which the weapon swings on by its own weight.
@export_range(0.0, 1.0, 0.05) var follow_through: float = 0.6

@export_group("Bones")
@export var hips_bone: StringName = &"hips"
@export var spine_bone: StringName = &"spine"
@export var head_bone: StringName = &"head"
## Forearm of the arm with the weapon, and of the other one.
@export var forearms: Array[StringName] = [&"forearm_front", &"forearm_back"]
## The near and the far foot. A foot takes the place that the other one had.
@export var feet: Array[StringName] = [&"foot_front", &"foot_back"]
@export var item_bone: StringName = &"held_item"


func create_state() -> RefCounted:
	return State.new()


func apply(pose: Pose, context: MotionContext, state: RefCounted) -> void:
	var memory: State = state as State
	var now: Dictionary[StringName, float] = _read(pose, context)
	memory.time += context.delta
	var is_free: bool = context.action.clip == null or context.action.is_leaving()
	if not is_free:
		memory.free = maxf(memory.free - context.delta / TAKE_OVER_TIME, 0.0)
	if context.just_turned and not memory.last.is_empty():
		memory.time = context.delta
		memory.free = 1.0 if is_free else 0.0
		memory.gap.clear()
		for key: StringName in now:
			memory.gap[key] = _mirrored(memory.last, key) - now[key]
			if key.ends_with("angle"):
				memory.gap[key] = wrapf(memory.gap[key], -PI, PI)
	var share: float = memory.time / duration
	if share < 1.0:
		# What a clip does with the body goes before the turn.
		var amount: float = weight * maxf(1.0 - context.action.weight, memory.free)
		for key: StringName in now:
			var left: float = _left(share)
			if key.begins_with("shoulder"):
				# Both shoulders in the middle look narrow, so they are quick to pass each other.
				left *= left
			now[key] += memory.gap.get(key, 0.0) * left * amount
		_write(pose, context, now, share, amount)
	memory.last = now


## Returns how much of the way is left after [param share] of the time. It sets off at full speed.
func _left(share: float) -> float:
	return (1.0 - share) * (1.0 - share)


func _read(pose: Pose, context: MotionContext) -> Dictionary[StringName, float]:
	var found: Dictionary[StringName, float] = {}
	found[&"spine_angle"] = pose.get_rotation(spine_bone)
	for index: int in forearms.size():
		var arm: ArmSolver.Arm = _arm(pose, context, index)
		if arm == null:
			continue
		var polar: Vector2 = arm.polar()
		found[_key("arm", index, "angle")] = polar.x
		found[_key("arm", index, "reach")] = polar.y
		found[_key("shoulder", index, "x")] = _joint_x(pose, context, forearms[index])
	for index: int in feet.size():
		var target: Pose.FootTarget = pose.foot_targets.get(feet[index])
		if target != null:
			found[_key("foot", index, "x")] = target.ground_point.x
			found[_key("foot", index, "lift")] = target.lift
	if pose.held != null:
		found[&"held_angle"] = pose.held.angle
	return found


func _write(
	pose: Pose,
	context: MotionContext,
	wanted: Dictionary[StringName, float],
	share: float,
	amount: float
) -> void:
	var unit: float = context.leg_length / 100.0
	var middle: float = sin(PI * pow(share, 0.8)) * amount
	var grounded: float = 1.0 - context.air_amount
	pose.add_offset(hips_bone, Vector2(0.0, dip * unit * middle * grounded))
	var swing: float = wanted[&"spine_angle"] - pose.get_rotation(spine_bone) + lean * middle
	pose.add_rotation(spine_bone, swing)
	pose.add_rotation(head_bone, -swing * 0.6)
	for index: int in forearms.size():
		if not wanted.has(_key("arm", index, "angle")):
			continue
		var joint: StringName = context.rig.find_bone(forearms[index]).parent_name
		var across: float = wanted[_key("shoulder", index, "x")]
		across -= _joint_x(pose, context, forearms[index])
		pose.add_offset(joint, Vector2(across, 0.0))
		var arm: ArmSolver.Arm = _arm(pose, context, index)
		var angle: float = wanted[_key("arm", index, "angle")]
		var reach: float = wanted[_key("arm", index, "reach")]
		ArmSolver.reach(context, pose, arm, arm.point_at(angle, reach))
	for index: int in feet.size():
		var target: Pose.FootTarget = pose.foot_targets.get(feet[index])
		if target == null or not wanted.has(_key("foot", index, "x")):
			continue
		# One foot after the other.
		var step: float = sin(PI * clampf(share * 1.6 - 0.6 * index, 0.0, 1.0))
		target.ground_point.x = lerpf(
			target.ground_point.x, wanted[_key("foot", index, "x")], grounded
		)
		target.lift = lerpf(target.lift, wanted[_key("foot", index, "lift")], grounded)
		target.lift += step * step_height * unit * amount * grounded
	if pose.held != null and wanted.has(&"held_angle"):
		var turned: float = wanted[&"held_angle"] - pose.held.angle
		pose.held.angle += turned
		pose.held.tilt += weapon_tilt * middle * minf(absf(turned), 1.0)
		if share < follow_through:
			pose.held.firmness = maxf(pose.held.firmness, amount)


## Returns where [param key] was in [param last], seen from the other side.
func _mirrored(last: Dictionary[StringName, float], key: StringName) -> float:
	if key.begins_with("foot"):
		var other: StringName = _key("foot", 1 - int(key.get_slice("_", 1)), key.get_slice("_", 2))
		var before: float = last.get(other, 0.0)
		return -before if key.ends_with("x") else before
	var value: float = last.get(key, 0.0)
	return value if key.ends_with("reach") else -value


func _key(part: String, index: int, what: String) -> StringName:
	return StringName("%s_%d_%s" % [part, index, what])


func _joint_x(pose: Pose, context: MotionContext, forearm: StringName) -> float:
	var joint: StringName = context.rig.find_bone(forearm).parent_name
	return context.rig.find_bone(joint).rest_position.x + pose.get_offset(joint).x


func _arm(pose: Pose, context: MotionContext, index: int) -> ArmSolver.Arm:
	var item: BoneDefinition = context.rig.find_bone(item_bone) if index == 0 else null
	var grip: Vector2 = item.rest_position if item != null else Vector2.ZERO
	return ArmSolver.read(context, pose, forearms[index], grip)
