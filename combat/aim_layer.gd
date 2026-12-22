@tool
class_name AimLayer
extends MotionLayer
## Brings every blow and every block to where the mouse is.
##
## A thrust goes along the line from the shoulder to the mouse. A swing is turned toward the
## mouse by the [ActionLayer]; this pulls the arm in when the mouse is near, so that the outer
## part of the weapon passes over it. The hands of a block are held at [member guard_height].
## Put it right after the [ActionLayer]. One of these belongs to one character.

## Where along the weapon a swing should meet the mouse.
const SWEET_SPOT: float = 0.93
## The hand is not pulled in further than this, compared to a straight arm. Below 0 it is behind the
## shoulder.
const SHORTEST_REACH: float = -0.45
## How much of the way forward a thrust still has at the steepest.
const STEEPEST: float = 0.12
## How far off the mouse a swing still is, in radians, when the arm is all the way out and when it
## starts to go out.
const STRIKES_AT: Vector2 = Vector2(0.06, 0.4)
## The same for when the hand is where this layer wants it, and still where the clip has it.
const HELD_FROM: Vector2 = Vector2(0.9, 1.7)
## How far the weapon stays from the mouse until then, in character pixels.
const ROOM: float = 22.0
## How far the hips go down and forward for a low target, in leg lengths.
const DEEPEST_BEND: float = 0.45
## Targets further below the shoulder than this, in leg lengths, are struck from the knees, by this
## share of what they are lower.
const LEVEL: float = 0.35
const CROUCH: float = 0.75
## How far the arm is out, as a share of its length, where a thrust and a swing step in to.
const STEPS_IN_TO: Vector2 = Vector2(0.55, 0.3)
## How far the hips go back to make room, and how far the shoulder is from them, in leg lengths.
const FURTHEST_BACK: float = 0.3
const BACK_LENGTH: float = 0.5
## Furthest a swing is turned down, in radians.
const LOWEST_AIM: float = PI * 0.25
## Share of the wind-up after which the weapon is on its line.
const ON_LINE_BY: float = 0.55
## Share of the wind-up after which a swing is on its way to the mouse.
const COMES_DOWN_FROM: float = 0.8
## Hands and weapon of a block above the head: angle and reach of the arm, and the angle of
## the weapon.
const RAISED_ARM: Vector2 = Vector2(2.1, 0.86)
const RAISED_ANGLE: float = 2.0
const RAISED_SHIELD_ARM: Vector2 = Vector2(2.25, 0.72)

var rules: CombatRules
var definition: CharacterDefinition
var near_forearm: StringName
var far_forearm: StringName
var item_bone: StringName
var spine_bone: StringName
## Where the blow that is playing goes, in world space. It is set when the blow starts and does not
## follow the mouse from then on.
var aim_at: Vector2 = Vector2.INF:
	set(value):
		aim_at = value
		_last_off = 0.0
		room_ahead = INF
		_has_passed = false
## Height of the hands of a block, in character pixels above the ground.
var guard_height: float = 0.0
## How much further the fighter can step in, in pixels, before the weapon would go past the mouse.
## Below 0 they are too near.
var room_ahead: float = INF
## How far off the mouse the swing was a tick ago, in radians, and whether it is past it.
var _last_off: float = 0.0
var _has_passed: bool = false


func apply(pose: Pose, context: MotionContext, _state: RefCounted) -> void:
	var clip: ActionClip = context.action.clip
	if clip == null or rules == null or context.action.is_leaving():
		return
	if clip.kind == ActionClip.Kind.DEFENSE:
		_aim_guard(pose, context, clip)
	elif clip.strikes() and clip.strikes_with == ActionClip.Striker.WEAPON:
		_aim_blow(pose, context, clip)


func _aim_blow(pose: Pose, context: MotionContext, clip: ActionClip) -> void:
	var item: BoneDefinition = context.rig.find_bone(item_bone)
	if item == null or aim_at == Vector2.INF or clip.moves_shield:
		return
	_turn_exactly(pose, context, clip, item)
	var arm: ArmSolver.Arm = ArmSolver.read(context, pose, near_forearm, item.rest_position)
	if arm == null or pose.held == null:
		return
	var ready: float = smoothstep(0.0, clip.strike_from * ON_LINE_BY, context.action.time)
	var amount: float = ready * context.action.weight * rules.attacks.mouse_aim
	var to_mouse: Vector2 = (
		context.rig_to_world.affine_inverse() * aim_at - arm.shoulder
	)
	var is_thrust: bool = rules.attacks.kind_of(clip) == AttackBook.Kind.THRUST
	var full: float = item.tip.length() * SWEET_SPOT
	full += arm.length() * (STEPS_IN_TO.x if is_thrust else STEPS_IN_TO.y)
	room_ahead = (to_mouse.length() - full) * absf(context.rig_to_world.get_scale().x)
	if room_ahead < 0.0:
		_lean_back(pose, context, -room_ahead / absf(context.rig_to_world.get_scale().x), amount)
		arm = ArmSolver.read(context, pose, near_forearm, item.rest_position)
		to_mouse = context.rig_to_world.affine_inverse() * aim_at - arm.shoulder
	var too_far: float = to_mouse.length() - arm.length() - item.tip.length() * 0.9
	var too_high: float = (to_mouse.y - LEVEL * context.leg_length) * CROUCH
	if to_mouse.y > 0.0 and maxf(too_far, too_high) > 0.0:
		var bend: Vector2 = to_mouse.normalized() * maxf(too_far, 0.0)
		bend.y = maxf(bend.y, too_high)
		_bend_down(pose, context, bend, amount)
		arm = ArmSolver.read(context, pose, near_forearm, item.rest_position)
		to_mouse = context.rig_to_world.affine_inverse() * aim_at - arm.shoulder
	if is_thrust:
		to_mouse.x = maxf(to_mouse.x, absf(to_mouse.y) * STEEPEST + 0.01)
		var line: Vector2 = to_mouse.normalized()
		var out: float = (arm.hand - arm.shoulder).dot(line)
		var angle: float = atan2(line.x, line.y)
		pose.held.angle = lerp_angle(pose.held.angle, angle, amount)
		ArmSolver.reach(context, pose, arm, arm.hand.lerp(arm.shoulder + line * out, amount))
		return
	_swing_at(pose, context, arm, to_mouse, item.tip.length() + pose.held.slide, amount)


## Brings the outer end of a swing to the mouse, and not into what is above or below it. The
## hand stays back while the weapon comes around and goes out over the last bit of the way.
func _swing_at(
	pose: Pose,
	context: MotionContext,
	arm: ArmSolver.Arm,
	to_mouse: Vector2,
	length: float,
	amount: float
) -> void:
	var off: float = angle_difference(pose.held.angle, atan2(to_mouse.x, to_mouse.y))
	var away: float = absf(off)
	if context.action.time > context.action.clip.strike_from * COMES_DOWN_FROM:
		var has_crossed: bool = _last_off * off < 0.0 and absf(_last_off) + away < PI
		_has_passed = _has_passed or has_crossed
		_last_off = off
	var out: float = 1.0
	if not _has_passed:
		out = 1.0 - smoothstep(STRIKES_AT.x, STRIKES_AT.y, away)
	var held_back: float = to_mouse.length() - ROOM - length * cos(away)
	var full: float = to_mouse.length() - length * SWEET_SPOT
	var way: float = clampf(
		lerpf(minf(held_back, full), full, out), SHORTEST_REACH * arm.length(), arm.length()
	)
	var goal: Vector2 = arm.shoulder + to_mouse.normalized() * way
	var share: float = 1.0 - smoothstep(HELD_FROM.x, HELD_FROM.y, away)
	ArmSolver.reach(context, pose, arm, arm.hand.lerp(goal, share * amount))


## The [ActionLayer] turns a blow toward where the mouse is now, a little late. This turns it on to
## where it was when the blow started, without delay.
func _turn_exactly(
	pose: Pose, context: MotionContext, clip: ActionClip, item: BoneDefinition
) -> void:
	var arm: ArmSolver.Arm = ArmSolver.read(context, pose, near_forearm, item.rest_position)
	if arm == null or pose.held == null:
		return
	var eye: Vector2 = Vector2(0.0, -ActionLayer.AIM_HEIGHT * context.leg_length)
	var way: Vector2 = context.rig_to_world.affine_inverse() * aim_at - eye
	var wanted: float = clampf(atan2(way.y, absf(way.x)), -PI * 0.5, LOWEST_AIM)
	var ready: float = smoothstep(0.0, clip.strike_from, context.action.time)
	wanted *= lerpf(ActionLayer.WOUND_UP_AIM, 1.0, ready) * clip.aim_share()
	var rest: float = (wanted - pose.aim_turn) * context.action.weight
	pose.held.angle -= rest
	var place: Vector2 = arm.polar()
	ArmSolver.reach(context, pose, arm, arm.point_at(place.x - rest, place.y))


## Takes back what the clip leans in by up to [param room], for someone who is too near for the
## whole weapon.
func _lean_back(pose: Pose, context: MotionContext, room: float, amount: float) -> void:
	var back: float = minf(room, context.leg_length * FURTHEST_BACK)
	pose.offsets[&"hips"] = pose.get_offset(&"hips") - Vector2(back * amount, 0.0)
	var lean: float = pose.get_rotation(spine_bone)
	var less: float = (room - back) / (context.leg_length * BACK_LENGTH)
	pose.rotations[spine_bone] = lean - clampf(less, 0.0, maxf(lean, 0.0)) * amount


## Goes into the knees and forward by [param bend] for a low target, so that the blow comes in
## under the arms.
func _bend_down(pose: Pose, context: MotionContext, bend: Vector2, amount: float) -> void:
	var standing: float = amount * (1.0 - context.air_amount) * (1.0 - context.run_amount)
	bend = bend.limit_length(context.leg_length * DEEPEST_BEND)
	pose.offsets[&"hips"] = pose.get_offset(&"hips") + bend * standing


## Moves the guard between the one the clip has, a low one, and one over the head.
func _aim_guard(pose: Pose, context: MotionContext, clip: ActionClip) -> void:
	var low: ActionClip = rules.attacks.find_low_guard(definition)
	if low == null:
		return
	var key: ActionKey = low.keys[0]
	var share: float = guard_height / context.leg_length
	var down: float = 1.0 - smoothstep(rules.low_guard_at, rules.guard_at, share)
	var up: float = smoothstep(rules.guard_at, rules.high_guard_at, share)
	var amount: float = context.action.weight
	var unit: float = context.leg_length / 100.0
	if not is_zero_approx(down):
		pose.offsets[&"hips"] = pose.get_offset(&"hips").lerp(
			key.hips * unit, down * amount * (1.0 - context.air_amount) * (1.0 - context.move_amount)
		)
		var bent: float = deg_to_rad(key.torso)
		pose.rotations[spine_bone] = lerpf(pose.get_rotation(spine_bone), bent, down * amount)
	if clip.moves_shield:
		_move_hand(pose, context, far_forearm, key.far_arm, RAISED_SHIELD_ARM, Vector2(down, up))
		return
	_move_hand(pose, context, near_forearm, key.near_arm, RAISED_ARM, Vector2(down, up))
	if definition.weapon == null:
		_move_hand(pose, context, far_forearm, key.far_arm, RAISED_ARM, Vector2(down, up))
	elif pose.held != null and not _is_spinning(clip):
		pose.held.angle = lerpf(pose.held.angle, deg_to_rad(key.weapon_angle), down * amount)
		pose.held.angle = lerpf(pose.held.angle, RAISED_ANGLE, up * amount)


## [param low] is in the units of an [ActionKey]. [param shares] is how much of the low and of
## the raised place there is.
func _move_hand(
	pose: Pose,
	context: MotionContext,
	forearm: StringName,
	low: Vector2,
	raised: Vector2,
	shares: Vector2
) -> void:
	var grip: Vector2 = Vector2.ZERO
	if forearm == near_forearm and context.rig.find_bone(item_bone) != null:
		grip = context.rig.find_bone(item_bone).rest_position
	var arm: ArmSolver.Arm = ArmSolver.read(context, pose, forearm, grip)
	if arm == null:
		return
	var amount: float = context.action.weight
	var place: Vector2 = arm.polar()
	place = place.lerp(Vector2(deg_to_rad(low.x), low.y / 100.0), shares.x * amount)
	place = place.lerp(raised, shares.y * amount)
	ArmSolver.reach(context, pose, arm, arm.point_at(place.x, place.y))


## Some weapons are whirled to guard. They only go up and down.
func _is_spinning(clip: ActionClip) -> bool:
	return absf(clip.keys[-1].weapon_angle - clip.keys[0].weapon_angle) > 180.0
