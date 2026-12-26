class_name DragonFlightLayer
extends MotionLayer
## Moves a dragon as its [DragonPosture] says: wings, neck, jaw, tail and claws.
##
## A layer is shared by everyone with the same look, so give each dragon a copy of its own.

const NECK: Array[StringName] = [&"neck_1", &"neck_2", &"neck_3"]
const TAIL: Array[StringName] = [&"hips", &"tail_1", &"tail_2", &"tail_3", &"tail_4", &"tail_5"]
const SIDES: Array[StringName] = [&"near", &"far"]
## Turn of the three bones of a wing, in degrees: at the top and the bottom of a beat, folded back for a dive,
## half folded over its back when it stands, and hanging down.
const WING_UP: Array[float] = [34.0, 14.0, -16.0]
const WING_DOWN: Array[float] = [-62.0, -26.0, 24.0]
const WING_FOLDED: Array[float] = [-26.0, -24.0, -34.0]
const WING_PERCHED: Array[float] = [30.0, -34.0, -58.0]
const WING_LIMP: Array[float] = [-10.0, 20.0, 20.0]
## Turn of the neck bones, in degrees.
const NECK_STRETCH: Array[float] = [16.0, 22.0, 18.0]
const NECK_COIL: Array[float] = [-26.0, -16.0, 26.0]
const NECK_LIMP: Array[float] = [44.0, 30.0, -8.0]
## How far each bone is behind the one before it, as a share of a beat.
const WING_DELAY: float = 0.11
const TAIL_DELAY: float = 0.1
## The body rises with the down beat, in character pixels.
const HEAVE: float = 2.6
## How far down it is when it lies on the ground.
const LIES_AT: float = 20.0
const JAW_OPEN: float = 40.0
## Turn of thigh, shin and foot, and of upper arm, forearm and hand, in degrees, with the claws reaching out.
const LEG_REACH: Array[float] = [-34.0, -62.0, -18.0]
const ARM_REACH: Array[float] = [-58.0, 6.0, -14.0]
## The same trailing behind in fast flight.
const LEG_TRAIL: Array[float] = [52.0, 12.0, 30.0]
const ARM_TRAIL: Array[float] = [40.0, 26.0, 10.0]
## The same lying on the ground.
const LEG_LIMP: Array[float] = [78.0, 10.0, 20.0]
const ARM_LIMP: Array[float] = [-72.0, 0.0, 20.0]
## Speed, in character pixels per second, at which the legs trail.
const FAST: float = 260.0
## How much slower a turned tail follows the body.
const TAIL_LAG: float = 5.0


class State:
	extends RefCounted
	var phase: float = 0.0
	var sway: float = 0.0
	var trail: float = 0.0
	var tail_turn: float = 0.0


var posture: DragonPosture = DragonPosture.new()


func create_state() -> RefCounted:
	return State.new()


func apply(pose: Pose, context: MotionContext, state: RefCounted) -> void:
	var memory: State = state as State
	var alive: float = 1.0 - posture.limp
	memory.phase = fposmod(memory.phase + posture.pace * context.delta, 1.0)
	memory.sway = fposmod(memory.sway + 0.35 * context.delta, 1.0)
	var fast: float = clampf(context.rig_velocity.x / FAST, 0.0, 1.0) * (1.0 - posture.reach) * alive
	memory.trail = lerpf(memory.trail, fast, 1.0 - exp(-6.0 * context.delta))
	var strength: float = posture.beat * (1.0 - posture.fold) * (1.0 - posture.perch) * alive

	var heave: float = -sin((memory.phase - 0.2) * TAU) * HEAVE * strength
	pose.add_offset(&"body", Vector2(0.0, heave + LIES_AT * posture.limp))
	pose.add_rotation(&"body", posture.pitch + sin((memory.phase - 0.3) * TAU) * 0.035 * strength)
	_move_wings(pose, memory, strength)
	_move_neck(pose, memory, strength)
	_move_tail(pose, memory, context.delta, strength)
	for side: StringName in SIDES:
		var late: float = 0.0 if side == &"near" else 0.12
		var leg: Array[StringName] = [&"thigh_" + side, &"shin_" + side, &"foot_" + side]
		var arm: Array[StringName] = [&"arm_" + side, &"fore_" + side, &"hand_" + side]
		_move_limb(pose, leg, LEG_REACH, LEG_TRAIL, LEG_LIMP, memory, late)
		_move_limb(pose, arm, ARM_REACH, ARM_TRAIL, ARM_LIMP, memory, late)


func _move_wings(pose: Pose, memory: State, strength: float) -> void:
	for side: StringName in SIDES:
		var late: float = 0.0 if side == &"near" else 0.04
		for index: int in 3:
			var beat: float = sin((memory.phase - WING_DELAY * index - late) * TAU)
			var turn: float = (WING_UP[index] if beat > 0.0 else WING_DOWN[index]) * absf(beat) * strength
			turn += WING_FOLDED[index] * posture.fold + WING_PERCHED[index] * posture.perch
			turn = lerpf(turn, WING_LIMP[index] * (0.3 if side == &"far" else 1.0), posture.limp)
			pose.add_rotation(StringName("wing_%s_%d" % [side, index + 1]), deg_to_rad(turn))


func _move_neck(pose: Pose, memory: State, strength: float) -> void:
	var total: float = 0.0
	for index: int in NECK.size():
		var turn: float = NECK_STRETCH[index] * posture.stretch + NECK_COIL[index] * posture.coil
		turn += sin((memory.phase - 0.12 * index) * TAU) * 3.0 * strength
		turn += sin((memory.sway - 0.1 * index) * TAU) * 2.5 * (1.0 - posture.limp)
		turn = lerpf(turn, NECK_LIMP[index], posture.limp)
		total += turn
		pose.add_rotation(NECK[index], deg_to_rad(turn))
	# The head keeps looking where it wants to, whatever the neck and the body do.
	var level: float = posture.look - deg_to_rad(total) - posture.pitch
	pose.add_rotation(&"head", lerp_angle(level, 0.12 - deg_to_rad(total) - posture.pitch, posture.limp))
	var breath: float = 0.05 + 0.04 * sin(memory.sway * 2.0 * TAU)
	pose.add_rotation(&"jaw", deg_to_rad(JAW_OPEN) * maxf(posture.jaw, maxf(breath, posture.limp * 0.5)))


func _move_tail(pose: Pose, memory: State, delta: float, strength: float) -> void:
	memory.tail_turn = lerpf(memory.tail_turn, posture.pitch, 1.0 - exp(-TAIL_LAG * delta))
	var lag: float = clampf(memory.tail_turn - posture.pitch, -0.9, 0.9)
	for index: int in TAIL.size():
		var far_out: float = float(index) / (TAIL.size() - 1)
		var wave: float = sin((memory.phase - TAIL_DELAY * index - 0.35) * TAU) * 7.0 * strength
		wave += sin((memory.sway * 2.0 - TAIL_DELAY * index) * TAU) * 6.0 * far_out * (1.0 - posture.limp)
		wave = lerpf(wave, -1.5, posture.limp)
		pose.add_rotation(TAIL[index], deg_to_rad(wave) + lag / TAIL.size())


func _move_limb(
	pose: Pose,
	bones: Array[StringName],
	reaching: Array[float],
	trailing: Array[float],
	lying: Array[float],
	memory: State,
	late: float
) -> void:
	for index: int in bones.size():
		var swing: float = sin((memory.phase - 0.15 * index - late) * TAU) * 4.0 * posture.beat
		var turn: float = reaching[index] * posture.reach + trailing[index] * memory.trail + swing
		turn = lerpf(turn, lying[index], posture.limp)
		pose.add_rotation(bones[index], deg_to_rad(turn))
