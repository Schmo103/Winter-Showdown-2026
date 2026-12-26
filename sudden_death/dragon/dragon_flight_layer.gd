class_name DragonFlightLayer
extends MotionLayer
## Moves a dragon as its [DragonPosture] says: wings, neck, jaw, tail, legs and claws.
##
## A layer is shared by everyone with the same look, so give each dragon a copy of its own.

const NECK: Array[StringName] = [&"neck_1", &"neck_2", &"neck_3"]
const TAIL: Array[StringName] = [&"tail_1", &"tail_2", &"tail_3", &"tail_4", &"tail_5"]
const SIDES: Array[StringName] = [&"near", &"far"]
const LEG: Array[String] = ["thigh_", "shin_", "foot_"]
const ARM: Array[String] = ["arm_", "fore_", "hand_"]

## One beat of the wings: when, as a share of the beat, and the turn of the three bones of a wing in degrees,
## above 0 for up. Down goes fast with the wing spread and its tip trailing. Up goes with the wing drawn in.
const BEAT: Array[Vector4] = [
	Vector4(0.0, 40.0, 8.0, -4.0), Vector4(0.12, 30.0, 16.0, 20.0), Vector4(0.28, -14.0, 12.0, 24.0),
	Vector4(0.43, -54.0, -6.0, 8.0), Vector4(0.56, -48.0, -30.0, -30.0), Vector4(0.73, -6.0, -44.0, -52.0),
	Vector4(0.88, 32.0, -22.0, -40.0),
]
const WING_GLIDING: Vector3 = Vector3(10.0, 0.0, -4.0)
const WING_FLARED: Vector3 = Vector3(46.0, 10.0, 6.0)
const WING_FOLDED: Vector3 = Vector3(-24.0, -26.0, -40.0)
const WING_PERCHED: Vector3 = Vector3(30.0, -34.0, -58.0)
const WING_LIMP: Vector3 = Vector3(2.0, 14.0, 14.0)
## Turn of the neck bones, in degrees.
const NECK_STRETCH: Array[float] = [16.0, 22.0, 18.0]
const NECK_COIL: Array[float] = [-26.0, -16.0, 26.0]
const NECK_LIMP: Array[float] = [44.0, 30.0, -8.0]
## The body rises with the down beat and sinks after it, in character pixels.
const HEAVE: float = 5.0
const HEAVE_PITCH: float = 0.06
## How far down it is when it lies on the ground, and when its legs give all the way.
const LIES_AT: float = 20.0
const CROUCHES_BY: float = 13.0
const LUNGES_BY: float = 17.0
const JAW_OPEN: float = 40.0
## Turn of thigh, shin and foot, and of upper arm, forearm and hand, in degrees: drawn up in flight, trailing
## behind in fast flight, with the claws reaching out, and lying on the ground.
const LEG_TUCKED: Array[float] = [30.0, 26.0, 34.0]
const ARM_TUCKED: Array[float] = [22.0, -58.0, 62.0]
const LEG_TRAIL: Array[float] = [64.0, 14.0, 44.0]
const ARM_TRAIL: Array[float] = [48.0, -34.0, 66.0]
const LEG_REACH: Array[float] = [-34.0, -62.0, -18.0]
const ARM_REACH: Array[float] = [-58.0, 6.0, -14.0]
const LEG_LIMP: Array[float] = [78.0, 10.0, 20.0]
const ARM_LIMP: Array[float] = [-72.0, 0.0, 20.0]
## Speed, in character pixels per second, at which the legs and the tail trail.
const FAST: float = 260.0
## How stiff the tail is where it starts and at its end, and how much of its swing it loses.
const TAIL_STIFF: Vector2 = Vector2(17.0, 9.0)
const TAIL_DAMPING: float = 0.5
const TAIL_BENDS: float = 0.62
## How much the tail streams along the way it flies.
const TAIL_STREAMS: float = 0.3
## How far the body rears up in the middle of a turn, in radians, and how high it steps on the ground.
const TURN_PITCH: float = -0.3
const TURN_STEP: float = 6.0


class State:
	extends RefCounted
	var phase: float = 0.0
	var sway: float = 0.0
	var trail: float = 0.0
	## Turn of each tail bone from how it is at rest, seen from outside, and how fast that changes.
	var tail: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0, 0.0]
	var tail_speed: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0, 0.0]


var posture: DragonPosture = DragonPosture.new()

var _rest: Dictionary[StringName, Transform2D] = {}


func create_state() -> RefCounted:
	return State.new()


func apply(pose: Pose, context: MotionContext, state: RefCounted) -> void:
	var memory: State = state as State
	if _rest.is_empty():
		_rest = RigKinematics.global_transforms(context.bones_parent_first, null)
	var alive: float = 1.0 - posture.limp
	var is_flying: float = (1.0 - posture.planted) * alive
	memory.phase = fposmod(memory.phase + posture.pace * context.delta, 1.0)
	memory.sway = fposmod(memory.sway + 0.35 * context.delta, 1.0)
	var fast: float = clampf(context.rig_velocity.x / FAST, 0.0, 1.0)
	memory.trail = lerpf(memory.trail, fast, 1.0 - exp(-4.0 * context.delta))
	var strength: float = posture.beat * (1.0 - posture.fold) * (1.0 - posture.perch) * alive
	var turning: float = sin(posture.turn * PI)

	var breath: float = sin(memory.sway * 3.0 * TAU) * posture.planted * alive
	var down: float = LIES_AT * posture.limp + CROUCHES_BY * posture.crouch + breath * 0.9
	down += sin((memory.phase - 0.16) * TAU) * -HEAVE * strength
	var pitch: float = posture.pitch + sin((memory.phase - 0.3) * TAU) * HEAVE_PITCH * strength
	pitch += TURN_PITCH * turning * is_flying - breath * 0.012
	pose.add_offset(&"body", Vector2(LUNGES_BY * posture.lunge, down))
	pose.add_rotation(&"body", pitch)
	_move_wings(pose, memory, strength, turning * is_flying, breath)
	_move_neck(pose, memory, strength, pitch, breath)
	_move_tail(pose, context, memory, pitch, strength, alive)
	for side: StringName in SIDES:
		var late: float = 0.0 if side == &"near" else 0.12
		var lift: float = TURN_STEP * maxf(sin((posture.turn * 2.0 - late * 4.0) * PI), 0.0)
		_move_limb(pose, LEG, side, [LEG_TUCKED, LEG_TRAIL, LEG_REACH, LEG_LIMP], memory, late, lift, pitch)
		_move_limb(pose, ARM, side, [ARM_TUCKED, ARM_TRAIL, ARM_REACH, ARM_LIMP], memory, late, lift, pitch)


func _move_wings(pose: Pose, memory: State, strength: float, turning: float, breath: float) -> void:
	for side: StringName in SIDES:
		var late: float = 0.0 if side == &"near" else 0.025
		var spread: Vector3 = WING_GLIDING.lerp(WING_FLARED, clampf(posture.flare + turning * 0.7, 0.0, 1.2))
		var flutter: float = sin((memory.phase * 2.0 - late) * TAU) * 2.0
		spread += Vector3(flutter * 0.5, flutter, flutter * 1.4)
		var turn: Vector3 = spread.lerp(_beat_at(memory.phase - late), clampf(strength, 0.0, 1.15))
		turn = turn.lerp(WING_FOLDED, posture.fold)
		turn = turn.lerp(WING_PERCHED + Vector3(2.0, -2.0, -2.0) * breath, posture.perch)
		turn = turn.lerp(WING_LIMP * (0.3 if side == &"far" else 1.0), posture.limp * (1.0 - posture.flare))
		for index: int in 3:
			pose.add_rotation(StringName("wing_%s_%d" % [side, index + 1]), deg_to_rad(turn[index]))


## Returns the turns of the wing bones at [param phase] of a beat, smoothly between those of [constant BEAT].
func _beat_at(phase: float) -> Vector3:
	var at: float = fposmod(phase, 1.0)
	var count: int = BEAT.size()
	var next: int = 0
	while next < count and BEAT[next].x <= at:
		next += 1
	var keys: Array[Vector4] = []
	for step: int in range(-2, 2):
		var index: int = next + step
		keys.append(BEAT[posmod(index, count)] + Vector4(floorf(float(index) / count), 0.0, 0.0, 0.0))
	var share: float = (at - keys[1].x) / (keys[2].x - keys[1].x)
	var turn: Vector4 = keys[1].cubic_interpolate_in_time(
		keys[2], keys[0], keys[3], share, keys[2].x - keys[1].x, keys[0].x - keys[1].x, keys[3].x - keys[1].x
	)
	return Vector3(turn.y, turn.z, turn.w)


func _move_neck(pose: Pose, memory: State, strength: float, pitch: float, breath: float) -> void:
	var total: float = pitch
	var shake: float = posture.tremble * sin(memory.phase * 11.0 * TAU)
	for index: int in NECK.size():
		var turn: float = NECK_STRETCH[index] * posture.stretch + NECK_COIL[index] * posture.coil
		# It gives with the body, so that the head stays where it is.
		turn += sin((memory.phase - 0.16 - 0.05 * index) * TAU) * -4.5 * strength
		turn += sin((memory.sway - 0.1 * index) * TAU) * 2.5 * (1.0 - posture.limp)
		turn += breath * 2.2 + shake * 1.6
		turn = deg_to_rad(lerpf(turn, NECK_LIMP[index], posture.limp))
		total += turn
		pose.add_rotation(NECK[index], turn)
	# The head keeps looking where it wants to, whatever the neck and the body do.
	var level: float = posture.look + shake * 0.05
	pose.add_rotation(&"head", lerp_angle(level, 0.12, posture.limp) - total)
	var idle: float = 0.05 + 0.04 * sin(memory.sway * 2.0 * TAU)
	var open: float = maxf(posture.jaw, maxf(idle, posture.limp * 0.5)) + shake * 0.12
	pose.add_rotation(&"jaw", deg_to_rad(JAW_OPEN) * open)


## The tail hangs on the body like a whip: each bone follows the one before it, with its own weight.
func _move_tail(
	pose: Pose, context: MotionContext, memory: State, pitch: float, strength: float, alive: float
) -> void:
	var delta: float = minf(context.delta, 0.034)
	var way: Vector2 = context.rig_velocity
	var stream: float = clampf(atan2(way.y, maxf(absf(way.x), 60.0)), -0.8, 0.8)
	var pull: float = clampf(way.length() / FAST, 0.0, 1.0) * TAIL_STREAMS * (1.0 - posture.planted)
	var before: float = pitch
	for index: int in TAIL.size():
		var far_out: float = float(index) / (TAIL.size() - 1)
		var bend: float = sin((memory.phase - 0.12 * index - 0.3) * TAU) * 0.1 * strength
		bend += sin((memory.sway * 2.0 - 0.13 * index) * TAU) * 0.13 * far_out * alive
		# On the ground it lies in a curve that ends in the air.
		bend += lerpf(-0.12, 0.2, far_out) * posture.planted * alive
		var goal: float = lerpf(before + bend, stream, pull)
		goal = lerpf(goal, -0.03, posture.limp)
		var stiff: float = lerpf(TAIL_STIFF.x, TAIL_STIFF.y, far_out)
		var speed: float = memory.tail_speed[index]
		speed += (stiff * stiff * (goal - memory.tail[index]) - 2.0 * TAIL_DAMPING * stiff * speed) * delta
		var turn: float = memory.tail[index] + speed * delta
		if absf(turn - before) > TAIL_BENDS:
			turn = before + clampf(turn - before, -TAIL_BENDS, TAIL_BENDS)
			speed *= 0.5
		memory.tail[index] = turn
		memory.tail_speed[index] = speed
		pose.add_rotation(TAIL[index], turn - before)
		before = turn


## Moves a leg or an arm. [param ways] are its turns drawn up, trailing, reaching and lying down.
func _move_limb(
	pose: Pose, limb: Array[String], side: StringName, ways: Array[Array], memory: State, late: float, lift: float,
	pitch: float
) -> void:
	var standing: PackedFloat32Array = [0.0, 0.0, 0.0]
	if posture.planted > 0.0:
		standing = _stand_on(limb, side, pose.get_offset(&"body"), pitch, lift)
	for index: int in 3:
		var turn: float = lerpf(ways[0][index], ways[1][index], memory.trail)
		turn += sin((memory.phase - 0.1 - 0.12 * index - late) * TAU) * 6.0 * posture.beat
		turn = lerpf(turn, ways[2][index], posture.reach)
		turn = deg_to_rad(lerpf(turn, ways[3][index], posture.limp))
		turn = lerpf(turn, standing[index], posture.planted)
		pose.add_rotation(StringName(limb[index] + side), turn)


## Returns the turns of the three bones of a leg whose foot stays on its spot, with the body moved by
## [param offset] and turned by [param pitch].
func _stand_on(
	limb: Array[String], side: StringName, offset: Vector2, pitch: float, lift: float
) -> PackedFloat32Array:
	var joint: Vector2 = _rest[StringName(limb[0] + side)].origin
	var knee: Vector2 = _rest[StringName(limb[1] + side)].origin
	var foot: Vector2 = _rest[StringName(limb[2] + side)].origin
	var middle: Vector2 = _rest[&"body"].origin
	var from: Vector2 = middle + offset + (joint - middle).rotated(pitch)
	var upper: float = joint.distance_to(knee)
	var lower: float = knee.distance_to(foot)
	var way: Vector2 = foot - Vector2(0.0, lift) - from
	var far: float = clampf(way.length(), absf(upper - lower) + 0.5, upper + lower - 0.1)
	var side_of_knee: float = signf((foot - joint).cross(knee - joint))
	var bend: float = acos(clampf((upper * upper + far * far - lower * lower) / (2.0 * upper * far), -1.0, 1.0))
	var first: float = way.angle() + bend * side_of_knee
	var new_knee: Vector2 = from + Vector2.from_angle(first) * upper
	var second: float = (from + way.normalized() * far - new_knee).angle()
	var first_turn: float = wrapf(first - (knee - joint).angle(), -PI, PI)
	var second_turn: float = wrapf(second - (foot - knee).angle(), -PI, PI)
	return [wrapf(first_turn - pitch, -PI, PI), wrapf(second_turn - first_turn, -PI, PI), -second_turn]
