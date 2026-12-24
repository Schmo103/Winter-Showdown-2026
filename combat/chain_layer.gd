@tool
class_name ChainLayer
extends WeaponChainLayer
## Swings the weight of a flail. Takes the place of the addon's [WeaponChainLayer].
##
## The weight is a pendulum on the end of the haft, so all there is to remember is its angle and how
## fast that changes. The chain stays taut and trails a little. In a strike the haft leads the
## weight, so that it lands where the blow is aimed. Then it flies on, swings out and comes to rest.
## Angles are measured from straight down toward the right, in world space.

## Pull of gravity, in character pixels per second squared.
const WEIGHT: float = 1500.0
## How fast a free swing dies down.
const DAMPING: float = 2.6
const FASTEST: float = 26.0
## Fastest change of the speed of the haft that still swings the weight, in leg lengths per second
## squared.
const STRONGEST_PULL: float = 130.0
## Share of the way to the line of the haft that the weight is brought in 1/60 of a second.
const LEADS: float = 0.93
## Share of the wind-up after which the haft begins to lead, and seconds it goes on after the strike.
const LEADS_FROM: float = 0.55
const LETS_GO_IN: float = 0.08
## The haft lets go of the weight once it has less than this share of its greatest speed.
const LETS_GO_AT: float = 0.3
## How far the weight stays above the ground, in pixels.
const ABOVE_GROUND: float = 3.0
## Share of the speed of a strike that the weight flies on with.
const FLIES_ON: float = 0.55
## Slowest it flies on, in radians per second, so that it does not stay up in the air.
const LEAST_FLIGHT: float = 13.0
## A chain can't hold the weight up. The pull of gravity grows by this much when it is right above
## the haft, so that it falls off to a side instead of balancing there.
const FALLS_OFF: float = 2.0
## Radians that the outer end of the chain trails for each radian per second, and at most.
const TRAILS: float = 0.05
const MOST_BEND: float = 1.1
const BENDS_IN: float = 0.05
const STEPS: int = 6

var recoil: WeaponRecoil

var angle: float = 0.0
var speed: float = 0.0
var bend: float = 0.0
var _haft: float = 0.0
## How far the weight was from the line of the haft, and how much the haft led it.
var _off: float = 0.0
var _led: float = 0.0
## Fastest that the weight went in the strike that is playing.
var _strike_speed: float = 0.0
var _tip_speed: float = 0.0
## Seconds since the haft let go of the weight in the blow that is playing, or below 0.
var _free_for: float = -1.0
var _clip_time: float = 0.0
var _root: Vector2 = Vector2.INF
var _root_speed: Vector2 = Vector2.ZERO
var _was_stopped: bool = false


## Takes over how [param other] is set up.
func take_after(other: WeaponChainLayer) -> void:
	item_bone = other.item_bone
	chain = other.chain
	snap_distance = other.snap_distance


func finish(pose: Pose, context: MotionContext, state: RefCounted) -> void:
	if not fits(context.rig):
		return
	var rope: WeightedChain = (state as State).chain
	var bones: Dictionary[StringName, Transform2D] = RigKinematics.global_transforms(
		context.bones_parent_first, pose
	)
	var end: Vector2 = bones[item_bone] * (_find_hook(context.rig) * pose.get_scale(item_bone))
	var root: Vector2 = context.rig_to_world * end
	var way: Vector2 = context.rig_to_world.basis_xform(bones[item_bone].basis_xform(Vector2.DOWN))
	var haft: float = atan2(way.x, way.y)
	var lengths: PackedFloat32Array = _link_lengths(context)
	var is_new: bool = rope.points.size() != lengths.size() + 1
	if is_new or _root.distance_to(root) > snap_distance:
		_start_at(root, haft)
	if context.just_turned:
		angle = -angle
		speed = -speed
		bend = -bend
		_start_at(root, haft, false)
	# A weapon that is turned toward the viewer looks shorter, and its chain with it.
	var led: float = _leads(context)
	var seen: float = cos(pose.held.tilt) if pose.held != null else 1.0
	var size: float = lerpf(1.0, maxf(seen, 0.2), led)
	if context.delta <= DamageableCharacter.SHORT_STEP:
		# The pose of a moment ago is shown again, and the weight goes back along with the haft.
		angle = lerp_angle(angle, haft + _off, maxf(led, _led))
	elif recoil == null or recoil.wait <= 0.0:
		_swing(context, root, haft, lengths, led)
	_lay(rope, root, lengths, size)
	_stay_above_ground(rope, context, lengths, size, led)
	_place_bones(pose, context, rope, end)


func _start_at(root: Vector2, haft: float, hangs: bool = true) -> void:
	if hangs:
		angle = 0.0
		speed = 0.0
		bend = 0.0
	_root = root
	_root_speed = Vector2.ZERO
	_haft = haft


## Returns how much the haft leads the weight now, from 0 to 1.
func _leads(context: MotionContext) -> float:
	var clip: ActionClip = context.action.clip
	if clip == null or not clip.leaves_streak() or recoil != null and recoil.is_stopped():
		return 0.0
	var time: float = context.action.time
	if _free_for >= 0.0:
		return 1.0 - smoothstep(0.0, LETS_GO_IN, _free_for)
	return smoothstep(clip.strike_from * LEADS_FROM, clip.strike_from, time)


func _swing(
	context: MotionContext, root: Vector2, haft: float, lengths: PackedFloat32Array, led: float
) -> void:
	var length: float = 0.0
	for link: float in lengths:
		length += link
	var root_speed: Vector2 = (root - _root) / context.delta
	var strongest: float = context.to_world_length(context.leg_length) * STRONGEST_PULL
	var pull: Vector2 = ((root_speed - _root_speed) / context.delta).limit_length(strongest)
	pull *= 1.0 - led
	_root = root
	_root_speed = root_speed
	_watch_strike(context, root_speed.length() + absf(angle_difference(_haft, haft)) / context.delta * length)
	var is_stopped: bool = recoil != null and recoil.is_stopped()
	if is_stopped and not _was_stopped:
		# It ran into something and comes back.
		speed = -_strike_speed * FLIES_ON
		_strike_speed = 0.0
	elif _led >= 1.0 and led < 1.0:
		speed = _strike_speed * FLIES_ON
		speed = signf(speed) * maxf(absf(speed), LEAST_FLIGHT * absf(sin(angle * 0.5)))
		_strike_speed = 0.0
	_was_stopped = is_stopped
	var before: float = angle
	var step: float = context.delta / STEPS
	var gravity_now: float = context.to_world_length(WEIGHT)
	for count: int in STEPS:
		var along: Vector2 = Vector2(cos(angle), -sin(angle))
		var fall: float = gravity_now * (1.0 + FALLS_OFF * maxf(-cos(angle), 0.0))
		speed += (-fall * sin(angle) - pull.dot(along)) / length * step * (1.0 - led)
		speed = clampf(speed * exp(-DAMPING * step), -FASTEST, FASTEST)
		angle += speed * step
	if led > 0.0:
		var share: float = 1.0 - pow(1.0 - LEADS * led, context.delta * 60.0)
		angle = lerp_angle(angle, haft, share)
		var now: float = clampf(angle_difference(before, angle) / context.delta, -FASTEST, FASTEST)
		speed = lerpf(speed, now, led)
		if absf(now) > absf(_strike_speed) and context.action.time >= context.action.clip.strike_from:
			_strike_speed = now
	angle = wrapf(angle, -PI, PI)
	var trail: float = clampf(-speed * TRAILS, -MOST_BEND, MOST_BEND) * (1.0 - led)
	bend = lerpf(bend, trail, 1.0 - exp(-context.delta / BENDS_IN))
	_haft = haft
	_off = angle_difference(haft, angle)
	_led = led


## Finds out when the strike is over, from how fast the end of the weapon goes.
func _watch_strike(context: MotionContext, now: float) -> void:
	var clip: ActionClip = context.action.clip
	if clip == null or not clip.leaves_streak() or context.action.time < _clip_time:
		_free_for = -1.0
		_tip_speed = 0.0
		_clip_time = context.action.time if clip != null else 0.0
		return
	_clip_time = context.action.time
	if _free_for >= 0.0:
		_free_for += context.delta
	elif _clip_time > clip.strike_from:
		_tip_speed = maxf(_tip_speed, now)
		if _clip_time > clip.strike_to or now < _tip_speed * LETS_GO_AT:
			_free_for = 0.0


## Puts the joints of [param rope] on a slight bow around [member angle].
func _lay(rope: WeightedChain, root: Vector2, lengths: PackedFloat32Array, size: float) -> void:
	var points: PackedVector2Array = [root]
	for index: int in lengths.size():
		var out: float = float(index) / maxf(lengths.size() - 1, 1) - 0.5
		var link: float = angle + bend * out
		points.append(points[-1] + Vector2(sin(link), cos(link)) * lengths[index] * size)
	rope.points = points


func _stay_above_ground(
	rope: WeightedChain,
	context: MotionContext,
	lengths: PackedFloat32Array,
	size: float,
	led: float
) -> void:
	var weight_bone: BoneDefinition = context.rig.find_bone(chain[-1])
	var radius: float = context.to_world_length(weight_bone.tip.length() * 0.5)
	var root: Vector2 = rope.points[0]
	var lowest: float = _floor_at(rope.points[-1], context) - radius - ABOVE_GROUND
	if rope.points[-1].y <= lowest or lowest <= root.y and led <= 0.0:
		return
	if led > 0.0:
		# In a low sweep it drags over the ground.
		for index: int in range(1, rope.points.size()):
			rope.points[index].y = minf(rope.points[index].y, lowest)
		return
	var length: float = root.distance_to(rope.points[-1])
	var side: float = 1.0 if angle >= 0.0 else -1.0
	angle = side * acos(clampf((lowest - root.y) / maxf(length, 0.01), -1.0, 1.0))
	speed *= 0.6
	_lay(rope, root, lengths, size)
