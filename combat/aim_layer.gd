@tool
class_name AimLayer
extends MotionLayer
## Brings every blow and every block to where the mouse is.
##
## A thrust goes along the line from the shoulder to the mouse. A swing is turned toward the
## mouse by the [ActionLayer]; this pulls the arm in when the mouse is near, so that the outer
## part of the weapon passes over it. A block is held at the height in [member guard_height].
## Put it right after the [ActionLayer]. One of these belongs to one character.

## Where along the weapon a swing should meet the mouse.
const SWEET_SPOT: float = 0.72
## The arm is not pulled in further than this, compared to a straight arm.
const SHORTEST_REACH: float = 0.34
## How much of the way forward a thrust still has at the steepest.
const STEEPEST: float = 0.12
## How far off the mouse a swing still is, in radians, when the arm is stretched out and when it
## starts to.
const STRETCH_FROM: Vector2 = Vector2(0.35, 1.3)
## How far the hips go down and forward for a low target, in leg lengths.
const DEEPEST_BEND: float = 0.42
## Share of the wind-up after which the weapon is on its line.
const ON_LINE_BY: float = 0.85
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
## Height that a block covers, in character pixels above the ground.
var guard_height: float = 0.0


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
	if item == null or not context.input.has_look_target or clip.moves_shield:
		return
	var arm: ArmSolver.Arm = ArmSolver.read(context, pose, near_forearm, item.rest_position)
	if arm == null or pose.held == null:
		return
	var ready: float = smoothstep(0.0, clip.strike_from * ON_LINE_BY, context.action.time)
	var amount: float = ready * context.action.weight * rules.attacks.mouse_aim
	var to_mouse: Vector2 = (
		context.rig_to_world.affine_inverse() * context.input.look_target - arm.shoulder
	)
	var too_far: float = to_mouse.length() - arm.length() - item.tip.length() * 0.9
	if too_far > 0.0 and to_mouse.y > 0.0:
		_bend_down(pose, context, to_mouse, too_far, amount)
		arm = ArmSolver.read(context, pose, near_forearm, item.rest_position)
		to_mouse = (
			context.rig_to_world.affine_inverse() * context.input.look_target - arm.shoulder
		)
	if rules.attacks.kind_of(clip) == AttackBook.Kind.THRUST:
		to_mouse.x = maxf(to_mouse.x, absf(to_mouse.y) * STEEPEST + 0.01)
		var line: Vector2 = to_mouse.normalized()
		var out: float = (arm.hand - arm.shoulder).dot(line)
		var angle: float = atan2(line.x, line.y)
		pose.held.angle = lerp_angle(pose.held.angle, angle, amount)
		ArmSolver.reach(context, pose, arm, arm.hand.lerp(arm.shoulder + line * out, amount))
		return
	var length: float = item.tip.length() + pose.held.slide
	var place: Vector2 = arm.polar()
	var wanted: float = (to_mouse.length() - length * SWEET_SPOT) / arm.length()
	var goal: Vector2 = Vector2(place.x, minf(place.y, maxf(wanted, SHORTEST_REACH)))
	if wanted > place.y:
		# The arm stretches out toward the mouse as the weapon comes by.
		var toward: float = atan2(to_mouse.x, to_mouse.y)
		var away: float = absf(angle_difference(pose.held.angle, toward))
		var stretch: float = 1.0 - smoothstep(STRETCH_FROM.x, STRETCH_FROM.y, away)
		goal = place.lerp(Vector2(toward, 1.0), stretch)
	place = place.lerp(goal, amount)
	ArmSolver.reach(context, pose, arm, arm.point_at(place.x, place.y))


## Goes into the knees for a low target that is [param too_far] away otherwise.
func _bend_down(
	pose: Pose, context: MotionContext, to_mouse: Vector2, too_far: float, amount: float
) -> void:
	var standing: float = amount * (1.0 - context.air_amount) * (1.0 - context.run_amount)
	var bend: Vector2 = to_mouse.normalized() * minf(too_far, context.leg_length * DEEPEST_BEND)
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
