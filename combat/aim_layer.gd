@tool
class_name AimLayer
extends MotionLayer
## Brings every blow to where the mouse is.
##
## A thrust goes along the line from the shoulder to the mouse. A swing is turned toward the
## mouse by the [ActionLayer]; this pulls the arm in when the mouse is near, so that the outer
## part of the weapon passes over it. Put it right after the [ActionLayer]. One of these belongs to one character.

## Where along the weapon a swing should meet the mouse.
const SWEET_SPOT: float = 0.93
## The hand is not pulled in further than this, compared to a straight arm. Below 0 it is behind the
## shoulder.
const SHORTEST_REACH: float = 0.4
## How much of the way forward a thrust still has at the steepest.
const STEEPEST: float = 0.12
## How far off the mouse a swing still is, in radians, when the arm is all the way out and when it
## starts to go out.
const STRIKES_AT: Vector2 = Vector2(0.06, 0.4)
## The latter when there is nothing on the way that the weapon must not touch, which looks smoother.
const FREELY: float = 1.0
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
const STEPS_IN_TO: Vector2 = Vector2(0.75, 0.75)
## How far the hips go back to make room, and how far the shoulder is from them, in leg lengths.
const FURTHEST_BACK: float = 0.3
const BACK_LENGTH: float = 0.5
## Furthest a swing is turned down, in radians.
const LOWEST_AIM: float = PI * 0.25
## Share of the wind-up after which the weapon is on its line.
const ON_LINE_BY: float = 0.55
## The same for a stab: from when to when its point turns to the mouse.
const POINTS_AT: Vector2 = Vector2(0.1, 0.8)
## The hand of a stab comes from the hip. How far the arm is out, as a share of its length, where the
## hand starts to go to the line from the shoulder to the mouse, and where it is on it.
const ON_LINE_AT: Vector2 = Vector2(0.45, 0.92)
## Share of the wind-up after which a swing is on its way to the mouse.
const COMES_DOWN_FROM: float = 0.8
## Share of the crouch that goes with the step.
const STANDS_UP: float = 0.5

var rules: CombatRules
var definition: CharacterDefinition
var near_forearm: StringName
var far_forearm: StringName
var item_bone: StringName
var spine_bone: StringName
var front_foot: StringName
## How much of the step into the blow is taken, from 0 to 1.
var step: float = 1.0
## Whether nothing is in the way of a swing that it must not touch.
var is_free: bool = false
## Where the blow that is playing goes, in world space. It is set when the blow starts and does not
## follow the mouse from then on.
var aim_at: Vector2 = Vector2.INF:
	set(value):
		aim_at = value
		_last_off = 0.0
		room_ahead = INF
		_has_passed = false
## How far the weapon goes from the hand, with its chain if it has one, in character pixels.
var length: float = 0.0
## How much further the fighter can step in, in pixels, before the weapon would go past the mouse.
## Below 0 they are too near.
var room_ahead: float = INF
## How far off the mouse the swing was a tick ago, in radians, and whether it is past it.
var _last_off: float = 0.0
var _has_passed: bool = false


## Moves the goal of a blow that is still winding up.
func move_aim(goal: Vector2) -> void:
	var off: float = _last_off
	var room: float = room_ahead
	var has_passed: bool = _has_passed
	aim_at = goal
	_last_off = off
	room_ahead = room
	_has_passed = has_passed


## Returns whether a blow is playing that has to be aimed.
func is_needed(context: MotionContext) -> bool:
	var clip: ActionClip = context.action.clip
	if clip == null or rules == null or context.action.time >= clip.lead_out():
		return false
	if not clip.strikes() or clip.strikes_with != ActionClip.Striker.WEAPON:
		return false
	# A drawn blow stays as it is drawn.
	return rules.attacks.find_drawn(clip) == null


func apply(pose: Pose, context: MotionContext, _state: RefCounted) -> void:
	if is_needed(context):
		_aim_blow(pose, context, context.action.clip)


func _aim_blow(pose: Pose, context: MotionContext, clip: ActionClip) -> void:
	var item: BoneDefinition = context.rig.find_bone(item_bone)
	if item == null or aim_at == Vector2.INF or clip.moves_shield:
		return
	# After the blow the arm goes back to how it is drawn bit by bit.
	var is_thrust: bool = rules.attacks.kind_of(clip) == AttackBook.Kind.THRUST
	var over_by: float = clip.next_from if is_thrust else clip.lead_out()
	var stays: float = 1.0 - smoothstep(clip.strike_to, over_by, context.action.time)
	_turn_exactly(pose, context, clip, item, stays)
	var arm: ArmSolver.Arm = ArmSolver.read(context, pose, near_forearm, item.rest_position)
	if arm == null or pose.held == null:
		return
	var is_stab: bool = is_thrust and not rules.attacks.is_swipe(definition, clip)
	_shorten_step(pose, context)
	arm = ArmSolver.read(context, pose, near_forearm, item.rest_position)
	var on_line: Vector2 = POINTS_AT if is_stab else Vector2(0.0, ON_LINE_BY)
	on_line *= clip.strike_from
	var ready: float = smoothstep(on_line.x, on_line.y, context.action.time)
	var amount: float = ready * stays * context.action.weight * rules.attacks.mouse_aim
	var to_mouse: Vector2 = (
		context.rig_to_world.affine_inverse() * aim_at - arm.shoulder
	)
	var whole: float = length + pose.held.slide
	var full: float = whole * SWEET_SPOT
	full += arm.length() * (STEPS_IN_TO.x if is_stab else STEPS_IN_TO.y)
	room_ahead = (to_mouse.length() - full) * absf(context.rig_to_world.get_scale().x)
	if room_ahead < 0.0:
		_lean_back(pose, context, -room_ahead / absf(context.rig_to_world.get_scale().x), amount)
		arm = ArmSolver.read(context, pose, near_forearm, item.rest_position)
		to_mouse = context.rig_to_world.affine_inverse() * aim_at - arm.shoulder
	var too_far: float = to_mouse.length() - arm.length() - whole * 0.9
	var too_high: float = (to_mouse.y - LEVEL * context.leg_length) * CROUCH
	if to_mouse.y > 0.0 and maxf(too_far, too_high) > 0.0:
		var bend: Vector2 = to_mouse.normalized() * maxf(too_far, 0.0)
		bend.y = maxf(bend.y, too_high)
		_bend_down(pose, context, bend, amount)
		arm = ArmSolver.read(context, pose, near_forearm, item.rest_position)
		to_mouse = context.rig_to_world.affine_inverse() * aim_at - arm.shoulder
	if is_stab:
		_stab_at(pose, context, arm, to_mouse, amount)
		return
	_swing_at(pose, context, arm, to_mouse, whole, amount)


## Points the weapon at the mouse all the way. The hand goes from where it is drawn back to onto the line
## from the shoulder to the mouse as the arm stretches.
func _stab_at(
	pose: Pose, context: MotionContext, arm: ArmSolver.Arm, to_mouse: Vector2, amount: float
) -> void:
	to_mouse.x = maxf(to_mouse.x, absf(to_mouse.y) * STEEPEST + 0.01)
	var line: Vector2 = to_mouse.normalized()
	var hand: Vector2 = arm.hand - arm.shoulder
	var out: float = hand.length() * signf(hand.dot(line))
	var stretched: float = smoothstep(ON_LINE_AT.x, ON_LINE_AT.y, out / arm.length())
	hand = hand.lerp(line * out, stretched * amount)
	var way: Vector2 = to_mouse - hand
	if way.dot(line) < 1.0:
		way = line
	pose.held.angle = lerp_angle(pose.held.angle, atan2(way.x, way.y), amount)
	ArmSolver.reach(context, pose, arm, arm.shoulder + hand)


## Takes back what the clip steps in further than it has to.
func _shorten_step(pose: Pose, context: MotionContext) -> void:
	var standing: float = context.action.weight * (1.0 - context.air_amount)
	var less: float = (1.0 - step) * standing * (1.0 - context.run_amount)
	if less <= 0.0:
		return
	var unit: float = context.leg_length / 100.0
	var frame: ActionFrame = context.action.frame
	var hips: Vector2 = frame.pair(ActionFrame.HIPS_X).max(Vector2.ZERO) * unit
	pose.offsets[&"hips"] = pose.get_offset(&"hips") - hips * Vector2(less, less * STANDS_UP)
	if pose.foot_targets.has(front_foot):
		var foot: Pose.FootTarget = pose.foot_targets[front_foot]
		foot.ground_point.x -= maxf(frame.at(ActionFrame.FAR_FOOT_X), 0.0) * unit * less


## Brings the outer end of a swing to the mouse, and not into what is above or below it. The
## hand stays back while the weapon comes around and goes out over the last bit of the way.
func _swing_at(
	pose: Pose,
	context: MotionContext,
	arm: ArmSolver.Arm,
	to_mouse: Vector2,
	whole: float,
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
		out = 1.0 - smoothstep(STRIKES_AT.x, FREELY if is_free else STRIKES_AT.y, away)
	var held_back: float = to_mouse.length() - ROOM - whole * cos(away)
	var full: float = to_mouse.length() - whole * SWEET_SPOT
	var way: float = clampf(
		lerpf(minf(held_back, full), full, out), SHORTEST_REACH * arm.length(), arm.length()
	)
	var goal: Vector2 = arm.shoulder + to_mouse.normalized() * way
	var share: float = 1.0 - smoothstep(HELD_FROM.x, HELD_FROM.y, away)
	ArmSolver.reach(context, pose, arm, arm.hand.lerp(goal, share * amount))


## The [ActionLayer] turns a blow toward where the mouse is now, a little late. This turns it on to
## where it was when the blow started, without delay.
func _turn_exactly(
	pose: Pose, context: MotionContext, clip: ActionClip, item: BoneDefinition, amount: float
) -> void:
	var arm: ArmSolver.Arm = ArmSolver.read(context, pose, near_forearm, item.rest_position)
	if arm == null or pose.held == null:
		return
	var eye: Vector2 = Vector2(0.0, -ActionLayer.AIM_HEIGHT * context.leg_length)
	var way: Vector2 = context.rig_to_world.affine_inverse() * aim_at - eye
	var wanted: float = clampf(atan2(way.y, absf(way.x)), -PI * 0.5, LOWEST_AIM)
	var ready: float = smoothstep(0.0, clip.strike_from, context.action.time)
	wanted *= lerpf(ActionLayer.WOUND_UP_AIM, 1.0, ready) * clip.aim_share()
	var rest: float = (wanted - pose.aim_turn) * context.action.weight * amount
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

