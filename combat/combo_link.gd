class_name ComboLink
extends RefCounted
## Draws how one blow of a combo goes over into the next one.
##
## The weapon does not stop in between and nobody goes back to the stance. The arm swings on from the end of
## the first blow, folds as it comes past the body and is wound up for the second one in the same sweep. The
## foot that is behind steps through, so that a combo walks forward one foot after the other.

## The next blow takes over this long after the strike of the one before, in seconds.
const LEAVES_AFTER: float = 0.06
## What a link takes longer than the shortened wind-up of the blow, in seconds.
const SWEEPS_FOR: float = 0.05
## Time between two poses of a link, in seconds.
const STEP: float = 0.03
## How long the link into a finisher takes, in seconds.
const JOINS_FOR: float = 0.18
## How much of its speed the body takes along, and how far that carries it at the most, in the units of
## the numbers.
const SWINGS_ON: float = 0.8
const CARRIES: float = 14.0
## How far the arm folds in a wide sweep, in hundredths of its length, and how far the hips sink.
const FOLDS: float = 24.0
const WIDE_SWEEP: float = 110.0
const SINKS: float = 7.0
## How far the weapon turns against the forearm at the most without breaking the wrist, in degrees.
const WRIST: Vector2 = Vector2(-35.0, 112.0)
## How far apart the feet stand, in hundredths of a leg length.
const STANCE: float = 38.0
## How long the step into the next blow is, in seconds, and how high.
const STEPS_FOR: float = 0.25
const STEP_HEIGHT: float = 17.0
## How many times faster than drawn a kick in a combo plays.
const KICKS_FASTER: float = 1.5
## The numbers that go on at their speed, and those that only change over.
const SWEPT: Array[int] = [
	ActionFrame.HIPS_X, ActionFrame.HIPS_Y, ActionFrame.HIPS_TURN, ActionFrame.TORSO,
	ActionFrame.CHEST_TURN, ActionFrame.HEAD, ActionFrame.NEAR_ARM_ANGLE, ActionFrame.NEAR_ARM_REACH,
	ActionFrame.FAR_ARM_ANGLE, ActionFrame.FAR_ARM_REACH,
]
const CHANGED: Array[int] = [
	ActionFrame.FAR_HAND_ON_WEAPON, ActionFrame.FAR_GRIP, ActionFrame.WEAPON_SLIDE,
	ActionFrame.WEAPON_ROLL, ActionFrame.WEAPON_TILT,
]


## Returns when in [param clip] the next blow of a combo takes over.
static func leaves_at(clip: ActionClip) -> float:
	if clip.kind == ActionClip.Kind.DEFENSE:
		return clip.loop_from
	return minf(clip.strike_to + LEAVES_AFTER, clip.next_from)


## Returns the clip of [param blow] for right after [param before].
static func draw(before: ActionClip, blow: DrawnBlow) -> ActionClip:
	var clip: ActionClip = blow.clip.duplicate() as ActionClip
	var whole: float = blow.clip.strike_from * blow.follows_in + SWEEPS_FOR
	var sooner: float = blow.clip.strike_from - whole
	var old: ActionCurve = ActionCurve.new(before)
	var leaves: float = leaves_at(before)
	var from: PackedFloat32Array = old.sample(leaves)
	var speed: PackedFloat32Array = old.sample(leaves - 0.02)
	for channel: int in speed.size():
		speed[channel] = (from[channel] - speed[channel]) / 0.02
	var wound_up: ActionKey = _find_wound_up(blow.clip)
	var to: PackedFloat32Array = ActionFrame.read_key(wound_up)
	var length: float = wound_up.time - sooner
	var is_kick: bool = blow.clip.id == AttackBook.KICK
	var keys: Array[ActionKey] = []
	var count: int = maxi(roundi(length / STEP), 2)
	for index: int in count:
		var key: ActionKey = _sweep(from, speed, to, float(index) / count, length)
		key.time = maxf(length * index / count, 0.0)
		if is_kick:
			_join_feet(key, from, to, float(index) / count)
		keys.append(key)
	for key: ActionKey in blow.clip.keys:
		if key.time >= wound_up.time:
			var other: ActionKey = key.duplicate() as ActionKey
			other.time -= sooner
			keys.append(other)
	clip.keys = keys
	clip.length -= sooner
	clip.next_from -= sooner
	clip.strike_from -= sooner
	clip.strike_to -= sooner
	if is_kick:
		clip.speed = KICKS_FASTER
	else:
		_step_through(clip, blow, from, sooner)
	return clip


## Returns the first clip of [param finisher] for right after [param before]. The weapon swings on from the
## blow and right into the pose at [member Finisher.joins_at].
static func draw_into(before: ActionClip, finisher: Finisher) -> ActionClip:
	var clip: ActionClip = finisher.clip.duplicate() as ActionClip
	var old: ActionCurve = ActionCurve.new(before)
	var leaves: float = leaves_at(before)
	var from: PackedFloat32Array = old.sample(leaves)
	var speed: PackedFloat32Array = old.sample(leaves - 0.02)
	for channel: int in speed.size():
		speed[channel] = (from[channel] - speed[channel]) / 0.02
	var to: PackedFloat32Array = ActionCurve.new(finisher.clip).sample(finisher.joins_at)
	to[ActionFrame.WEAPON_ANGLE] = from[ActionFrame.WEAPON_ANGLE] + wrapf(
		to[ActionFrame.WEAPON_ANGLE] - from[ActionFrame.WEAPON_ANGLE], -180.0, 180.0
	)
	var sooner: float = finisher.joins_at - JOINS_FOR
	var keys: Array[ActionKey] = []
	var count: int = maxi(roundi(JOINS_FOR / STEP), 2)
	for index: int in count:
		var share: float = float(index) / count
		var key: ActionKey = _sweep(from, speed, to, share, JOINS_FOR)
		key.time = JOINS_FOR * share
		_join_feet(key, from, to, share)
		keys.append(key)
	for key: ActionKey in finisher.clip.keys:
		if key.time > finisher.joins_at - 0.005:
			var other: ActionKey = key.duplicate() as ActionKey
			other.time -= sooner
			other.travel -= Vector2(to[ActionFrame.TRAVEL_X], to[ActionFrame.TRAVEL_Y])
			other.near_foot -= Vector2(to[ActionFrame.TRAVEL_X], 0.0)
			other.far_foot -= Vector2(to[ActionFrame.TRAVEL_X], 0.0)
			keys.append(other)
	clip.keys = keys
	clip.length -= sooner
	clip.next_from = maxf(clip.next_from - sooner, 0.0)
	clip.strike_from -= sooner
	clip.strike_to -= sooner
	return clip


## Brings the feet to where the finisher has them, one after the other. The one that has further to go steps
## first.
static func _join_feet(
	key: ActionKey, from: PackedFloat32Array, to: PackedFloat32Array, share: float
) -> void:
	var gone: Vector2 = Vector2(from[ActionFrame.TRAVEL_X], to[ActionFrame.TRAVEL_X])
	var ways: PackedFloat32Array = []
	for foot: int in [ActionFrame.NEAR_FOOT_X, ActionFrame.FAR_FOOT_X]:
		ways.append(absf(to[foot] - gone.y - from[foot] + gone.x))
	for foot: int in 2:
		var is_first: bool = ways[foot] > ways[1 - foot] or foot == 0 and ways[0] == ways[1]
		var part: float = clampf(share * 2.0 - (0.0 if is_first else 1.0), 0.0, 1.0)
		var channel: int = [ActionFrame.NEAR_FOOT_X, ActionFrame.FAR_FOOT_X][foot]
		var place: Vector2 = Vector2(from[channel] - gone.x, from[channel + 1]).lerp(
			Vector2(to[channel] - gone.y, to[channel + 1]), smoothstep(0.0, 1.0, part)
		)
		place.y -= sin(part * PI) * minf(ways[foot] * 0.3, STEP_HEIGHT * 0.7)
		var pitch_at: int = [ActionFrame.NEAR_FOOT_PITCH, ActionFrame.FAR_FOOT_PITCH][foot]
		var pitch: float = lerpf(from[pitch_at], to[pitch_at], part)
		if foot == 0:
			key.near_foot = place
			key.near_foot_pitch = pitch
		else:
			key.far_foot = place
			key.far_foot_pitch = pitch


## Returns the last pose before the strike, from which the weapon swings.
static func _find_wound_up(clip: ActionClip) -> ActionKey:
	var best: ActionKey = clip.keys[0]
	for key: ActionKey in clip.keys:
		if key.time < clip.strike_from - 0.005:
			best = key
	return best


## Returns the pose [param share] of the way through the link.
static func _sweep(
	from: PackedFloat32Array,
	speed: PackedFloat32Array,
	to: PackedFloat32Array,
	share: float,
	length: float
) -> ActionKey:
	var now: PackedFloat32Array = from.duplicate()
	var eased: float = smoothstep(0.0, 1.0, share)
	for channel: int in SWEPT:
		var most: float = CARRIES if absf(to[channel]) > 1.5 or absf(from[channel]) > 1.5 else 0.3
		var on: float = clampf(speed[channel] * SWINGS_ON * length, -most * 3.0, most * 3.0)
		now[channel] = ActionCurve.cubic_interpolate_slopes(from[channel], to[channel], on, 0.0, share)
	for channel: int in CHANGED:
		now[channel] = lerpf(from[channel], to[channel], eased)
	var bump: float = sin(share * PI)
	var way: float = absf(to[ActionFrame.NEAR_ARM_ANGLE] - from[ActionFrame.NEAR_ARM_ANGLE])
	var reach: float = now[ActionFrame.NEAR_ARM_REACH] - FOLDS * bump * minf(way / WIDE_SWEEP, 1.0)
	now[ActionFrame.NEAR_ARM_REACH] = clampf(reach, 45.0, 100.0)
	now[ActionFrame.HIPS_Y] += SINKS * bump
	# The wrist decides where the weapon points, so that it never turns further than a hand can.
	var wrist: float = lerpf(_wrist_of(from), _wrist_of(to), eased)
	now[ActionFrame.WEAPON_ANGLE] = _forearm_of(now) + wrist
	var key: ActionKey = ActionKey.new()
	key.hips = Vector2(now[ActionFrame.HIPS_X], now[ActionFrame.HIPS_Y])
	key.hips_turn = now[ActionFrame.HIPS_TURN]
	key.torso = now[ActionFrame.TORSO]
	key.chest_turn = clampf(now[ActionFrame.CHEST_TURN], -1.0, 1.0)
	key.head = now[ActionFrame.HEAD]
	key.near_arm = Vector2(now[ActionFrame.NEAR_ARM_ANGLE], now[ActionFrame.NEAR_ARM_REACH])
	key.far_arm = Vector2(
		now[ActionFrame.FAR_ARM_ANGLE], clampf(now[ActionFrame.FAR_ARM_REACH], 45.0, 100.0)
	)
	key.far_hand_on_weapon = now[ActionFrame.FAR_HAND_ON_WEAPON]
	key.far_grip = now[ActionFrame.FAR_GRIP]
	key.weapon_slide = now[ActionFrame.WEAPON_SLIDE]
	key.weapon_angle = now[ActionFrame.WEAPON_ANGLE]
	key.weapon_roll = now[ActionFrame.WEAPON_ROLL]
	key.weapon_tilt = now[ActionFrame.WEAPON_TILT]
	return key


## Returns which way the forearm points, in degrees like the arm.
static func _forearm_of(frame: PackedFloat32Array) -> float:
	var reach: float = minf(frame[ActionFrame.NEAR_ARM_REACH] / 100.0, 1.0)
	return frame[ActionFrame.NEAR_ARM_ANGLE] + rad_to_deg(acos(reach))


static func _wrist_of(frame: PackedFloat32Array) -> float:
	var turn: float = frame[ActionFrame.WEAPON_ANGLE] - _forearm_of(frame)
	return clampf(wrapf(turn, -180.0, 180.0), WRIST.x, WRIST.y)


## Draws the feet of [param clip]: one stays where the blow before put it, and the one behind it steps
## through to where the blow is struck from.
static func _step_through(
	clip: ActionClip, blow: DrawnBlow, from: PackedFloat32Array, sooner: float
) -> void:
	var kicks: bool = clip.strikes_with in [ActionClip.Striker.NEAR_FOOT, ActionClip.Striker.FAR_FOOT]
	var gone: float = from[ActionFrame.TRAVEL_X]
	var near: float = from[ActionFrame.NEAR_FOOT_X] - gone
	var far: float = from[ActionFrame.FAR_FOOT_X] - gone
	var drawn: ActionCurve = ActionCurve.new(blow.clip)
	var near_ends: float = drawn.sample_channel(ActionFrame.NEAR_FOOT_X, blow.lands_at)
	var far_ends: float = drawn.sample_channel(ActionFrame.FAR_FOOT_X, blow.lands_at)
	var near_steps: bool = near_ends > far_ends
	var place: float = maxf(near_ends, far_ends)
	# The far foot stands in front in the stance.
	if not kicks and near_steps != (near < far + STANCE):
		near_steps = not near_steps
		place += STANCE if near_steps else -STANCE
	var lands: float = blow.lands_at - sooner
	var starts: float = maxf(lands - STEPS_FOR, 0.05)
	var pitch_at: int = ActionFrame.NEAR_FOOT_PITCH if near_ends > far_ends else ActionFrame.FAR_FOOT_PITCH
	var other_pitch: int = (
		ActionFrame.FAR_FOOT_PITCH if near_ends > far_ends else ActionFrame.NEAR_FOOT_PITCH
	)
	for key: ActionKey in clip.keys:
		var share: float = clampf(inverse_lerp(starts, lands, key.time), 0.0, 1.0)
		var stepping: float = near if near_steps else far
		var step: Vector2 = Vector2(lerpf(stepping, place, smoothstep(0.0, 1.0, share)), 0.0)
		step.y = -sin(share * PI) * STEP_HEIGHT if share < 0.999 else 0.0
		var turn: float = drawn.sample_channel(pitch_at, key.time + sooner) if share >= 1.0 else 0.0
		turn += sin(minf(share * 1.7, 1.0) * PI) * 26.0
		var standing: Vector2 = Vector2(far if near_steps else near, 0.0)
		var stands: float = drawn.sample_channel(other_pitch, maxf(key.time + sooner, 0.0))
		stands *= smoothstep(0.0, 0.2, key.time)
		if near_steps:
			key.near_foot = step
			key.near_foot_pitch = turn
			key.far_foot = standing
			key.far_foot_pitch = stands
		else:
			key.far_foot = step
			key.far_foot_pitch = turn
			key.near_foot = standing
			key.near_foot_pitch = stands
	_draw_travel(clip, blow, sooner)


## The body goes as far as in the blow itself, in the time that is left.
static func _draw_travel(clip: ActionClip, blow: DrawnBlow, sooner: float) -> void:
	var drawn: ActionCurve = ActionCurve.new(blow.clip)
	for key: ActionKey in clip.keys:
		key.travel.x = drawn.sample_channel(ActionFrame.TRAVEL_X, key.time + sooner)
	var skipped: float = clip.keys[0].travel.x
	var until: float = maxf(clip.strike_from, 0.05)
	for key: ActionKey in clip.keys:
		# What the wind-up had drawn before the link starts comes in along the way.
		key.travel.x -= skipped * (1.0 - smoothstep(0.0, until, key.time))
