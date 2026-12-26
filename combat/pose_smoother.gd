class_name PoseSmoother
extends RefCounted
## Takes the jerks out of how the bones of one fighter move. It comes after everything else that moves
## them, whether that is the library or the scripts.
##
## If a bone is suddenly somewhere else, as when a clip starts in the middle of another one, it goes on the
## way it moved and gets to the new place bit by bit. When the fighter turns around, the arms, what they hold
## and the legs swing over to the other side. Nothing changes while a pose moves on evenly, and never while a
## blow lands: then the bones are exactly where they are drawn.

## A bone that turns by this much more or less than in the last step jumps, in radians.
const JUMPS_BY: float = 0.13
## The same for how far the hips get, in character pixels.
const SHIFTS_BY: float = 4.0
## How quickly a jump is made up for. Most of it is over after four times 1 / this, in seconds.
const CATCHES_UP: float = 27.0
## The same for a blow that was moved on to meet another one, and how long that takes at the most, in seconds.
const MEETS: float = 60.0
const MEETS_WITHIN: float = 0.1
## How much of a jump counts as the bone really getting faster.
const BELIEVES: float = 0.3
## No bone is further behind than this, in radians, and the hips than this, in character pixels.
const FURTHEST: float = 3.3
const FURTHEST_SHIFT: float = 90.0
## Before a blow the bones have this long to get where they are drawn, in seconds.
const IS_THERE: float = 0.07
## The feet pass each other for this long, in seconds, and how long the end of that takes.
const PASSES_FOR: float = 0.22
const PASSES_OUT: float = 0.1
## An arm that would swing further than this goes the other way around, in radians.
const LONGEST_SWING: float = 3.8
## What is this small is over.
const NOTHING: float = 0.002
## Bones that swing by themselves begin with this.
const HANGS: String = "weapon_"
const FEET: Array[ActionClip.Striker] = [ActionClip.Striker.NEAR_FOOT, ActionClip.Striker.FAR_FOOT]
const HIPS: StringName = &"hips"
## What swings over to the other side when the fighter turns around. Wings, tails and hair go along.
const SWINGS: Array[StringName] = [
	&"spine",
	&"head",
	&"upper_arm_front",
	&"forearm_front",
	&"held_item",
	&"upper_arm_back",
	&"forearm_back",
	&"shield",
]
const THIGHS: Array[StringName] = [&"thigh_front", &"thigh_back"]

var _bones: Array[Node2D] = []
## The place of the parent of each bone in here, or -1.
var _parents: PackedInt32Array = []
## Which bones swing over when the fighter turns around.
var _swings: Array[bool] = []
## Which bones belong to a leg.
var _is_leg: Array[bool] = []
## The thigh, shin and foot of each leg.
var _legs: Array[PackedInt32Array] = []
var _root: Node2D
var _hips: Node2D
var _drawn: PackedFloat32Array = []
var _shown: PackedFloat32Array = []
## How far each bone turns in one step, without its jumps.
var _speeds: PackedFloat32Array = []
## How far each bone is from where it is drawn, and how quickly that changes.
var _behind: PackedFloat32Array = []
var _closes: PackedFloat32Array = []
var _hips_drawn: Vector2
var _hips_shown: Vector2
var _hips_speed: Vector2
var _hips_behind: Vector2
var _hips_closes: Vector2
var _clip: ActionClip
var _time: float = 0.0
var _facing: int = 0
## Whether the blow of this clip has met something, so that it doesn't matter anymore where it is.
var _has_landed: bool = false
## Seconds for which the bones get on faster.
var _meets_for: float = 0.0
var _rate: float = CATCHES_UP
var _passes_for: float = 0.0
var _is_ready: bool = false


## Returns whether [param nodes] are the bones of a body with hips and two legs.
static func fits(nodes: Dictionary[StringName, Node2D]) -> bool:
	return nodes.has(HIPS) and nodes.has(THIGHS[0]) and nodes.has(THIGHS[1])


func _init(rig: Array[BoneDefinition], nodes: Dictionary[StringName, Node2D]) -> void:
	var places: Dictionary[StringName, int] = {}
	for bone: BoneDefinition in rig:
		if bone.name.begins_with(HANGS):
			continue
		var parent: int = places.get(bone.parent_name, -1)
		places[bone.name] = _bones.size()
		_bones.append(nodes[bone.name])
		_parents.append(parent)
		_swings.append(bone.name in SWINGS)
		_is_leg.append(bone.name in THIGHS or (parent >= 0 and _is_leg[parent]))
	for thigh: StringName in THIGHS:
		var shin: int = _parents.find(places[thigh])
		_legs.append(PackedInt32Array([places[thigh], shin, _parents.find(shin)]))
	_root = _bones[0]
	_hips = nodes[HIPS]
	for numbers: PackedFloat32Array in [_drawn, _shown, _speeds, _behind, _closes]:
		numbers.resize(_bones.size())


## Forgets how the bones moved, for a fighter who was put somewhere else.
func forget() -> void:
	_is_ready = false


## Lets the bones get from where they were in the last tick to where they are now, after a blow was moved on.
func catch_up() -> void:
	if not _is_ready:
		return
	_meets_for = MEETS_WITHIN
	for index: int in _bones.size():
		_drawn[index] = _angle_of(index)
		_behind[index] = angle_difference(_drawn[index], _shown[index])
		_closes[index] = 0.0
		_speeds[index] = 0.0
		_bones[index].rotation += _behind[index]
	_hips_drawn = _root.transform * _hips.position
	_hips_behind = _hips_shown - _hips_drawn
	_hips_closes = Vector2.ZERO
	_hips_speed = Vector2.ZERO
	_root.position += _hips_shown - _root.transform * _hips.position


## Moves the bones from where they are drawn to where they are shown. [param delta] is 0 if the pose is only
## drawn once more, as after a hit.
func smooth(action: ActionPlayer, facing: int, is_struck: bool, delta: float) -> void:
	if not _is_ready:
		_start(action, facing)
		return
	var is_new: bool = action.clip != _clip or action.time < _time
	var is_held: bool = delta > 0.0 and action.clip != null and action.time == _time
	_has_landed = (_has_landed or is_held) and not is_new
	# What was held up or is new doesn't go on as before.
	var goes_on: float = float(delta > 0.0 and not is_new and not is_held)
	_clip = action.clip
	_time = action.time
	var share: float = 1.0 if is_struck or _has_landed else _share(action)
	# The legs don't matter for where a weapon is.
	var legs_share: float = 1.0 if _clip != null and _clip.strikes_with not in FEET else share
	var turns: bool = facing != _facing
	_facing = facing
	var hips: Vector2 = _root.transform * _hips.position
	_rate = MEETS if _meets_for > 0.0 else CATCHES_UP
	_meets_for -= delta
	var slows: float = exp(-_rate * delta)
	for index: int in _bones.size():
		var drawn: float = _angle_of(index)
		var behind: float = _behind[index]
		var closes: float = _closes[index]
		var own_share: float = legs_share if _is_leg[index] else share
		if behind != 0.0 or closes != 0.0:
			var pull: float = (closes + _rate * behind) * delta
			behind = (behind + pull) * slows
			closes = (closes - _rate * pull) * slows
			if own_share <= 0.0 or absf(behind) < NOTHING and absf(closes) < NOTHING * _rate:
				behind = 0.0
				closes = 0.0
		var expected: float = _speeds[index] * goes_on
		var turned: float = angle_difference(_drawn[index], drawn)
		var more: float = turned - expected
		if own_share >= 1.0 and absf(more) > JUMPS_BY:
			behind = clampf(behind - more, -FURTHEST, FURTHEST)
			turned = expected + more * BELIEVES * goes_on
			_drawn[index] = drawn
		if delta > 0.0:
			_speeds[index] = turned
		if delta > 0.0 or own_share <= 0.0:
			_drawn[index] = drawn
		_closes[index] = closes
		_behind[index] = behind
	if turns and share >= 1.0:
		_swing_over(hips)
		_passes_for = PASSES_FOR
	var stands_at: float = _lowest_ankle() if _passes_for > 0.0 else 0.0
	for index: int in _bones.size():
		var bone: Node2D = _bones[index]
		if _behind[index] != 0.0:
			bone.rotation += _behind[index] * (legs_share if _is_leg[index] else share)
		if delta > 0.0:
			_shown[index] = _angle_of(index)
	_smooth_hips(hips, delta, share, goes_on, slows)
	# Feet that pass each other would sink into the ground.
	if _passes_for > 0.0 and _root.rotation == 0.0:
		var sinks: float = maxf(_lowest_ankle() - stands_at, 0.0)
		_root.position.y -= sinks * minf(_passes_for / PASSES_OUT, 1.0) * share
	_passes_for -= delta


## Lets the body start from where it was before the fighter turned around: mirrored, so that an arm that
## pointed ahead comes down and up again on the other side. The feet pass each other.
func _swing_over(hips: Vector2) -> void:
	_hips_behind = Vector2(-_hips_shown.x - hips.x, _hips_behind.y)
	_hips_closes = Vector2.ZERO
	var before: PackedFloat32Array = []
	var now: PackedFloat32Array = []
	var ways: PackedFloat32Array = []
	for index: int in _bones.size():
		var parent: int = _parents[index]
		var carried: float = before[parent] if parent >= 0 else 0.0
		before.append(wrapf(carried + _shown[index], -PI, PI))
		carried = now[parent] if parent >= 0 else 0.0
		now.append(wrapf(carried + _angle_of(index), -PI, PI))
		var way: float = ways[parent] if parent >= 0 else 0.0
		if _swings[index]:
			way = -before[index] - now[index]
			if absf(way) > LONGEST_SWING:
				way = wrapf(way, -PI, PI)
			_put_behind(index, way - ways[parent])
		ways.append(way)
	for leg: PackedInt32Array in _legs:
		# The knee stays as bent as it was, so the foot starts where it was.
		var knee: float = _shown[leg[1]]
		var way: float = -before[leg[0]] - now[leg[0]] - 2.0 * _bend_of(leg, knee)
		way = wrapf(way, -PI, PI)
		var bends: float = angle_difference(_angle_of(leg[1]), knee)
		_put_behind(leg[0], way)
		_put_behind(leg[1], bends)
		_put_behind(leg[2], -way - bends)


func _lowest_ankle() -> float:
	var lowest: float = -INF
	for leg: PackedInt32Array in _legs:
		var place: Vector2 = _bones[leg[2]].position
		place = _hips.transform * (_bones[leg[0]].transform * (_bones[leg[1]].transform * place))
		lowest = maxf(lowest, (_root.transform * place).y)
	return lowest


func _put_behind(index: int, way: float) -> void:
	_behind[index] = way
	_closes[index] = 0.0
	_speeds[index] = 0.0


## Returns how far the ankle of [param leg] is turned from the way of the thigh if the knee is at
## [param knee].
func _bend_of(leg: PackedInt32Array, knee: float) -> float:
	return (_bones[leg[1]].position + _bones[leg[2]].position.rotated(knee)).angle() - PI * 0.5


## Moves the whole body so that the hips get to [param drawn] bit by bit.
func _smooth_hips(
	drawn: Vector2, delta: float, share: float, goes_on: float, slows: float
) -> void:
	var pull: Vector2 = (_hips_closes + _hips_behind * _rate) * delta
	_hips_behind = (_hips_behind + pull) * slows
	_hips_closes = (_hips_closes - pull * _rate) * slows
	if share <= 0.0:
		_hips_behind = Vector2.ZERO
		_hips_closes = Vector2.ZERO
	var expected: Vector2 = _hips_speed * goes_on
	var moved: Vector2 = drawn - _hips_drawn
	var more: Vector2 = moved - expected
	if share >= 1.0 and more.length() > SHIFTS_BY:
		_hips_behind = (_hips_behind - more).limit_length(FURTHEST_SHIFT)
		moved = expected + more * BELIEVES * goes_on
		_hips_drawn = drawn
	if delta > 0.0:
		_hips_speed = moved
	if delta > 0.0 or share <= 0.0:
		_hips_drawn = drawn
	var shown: Vector2 = drawn + _hips_behind * share
	_root.position += shown - _root.transform * _hips.position
	if delta > 0.0:
		_hips_shown = shown


func _start(action: ActionPlayer, facing: int) -> void:
	_is_ready = true
	_clip = action.clip
	_time = action.time
	_facing = facing
	_has_landed = false
	_meets_for = 0.0
	_passes_for = 0.0
	for index: int in _bones.size():
		_drawn[index] = _angle_of(index)
		_shown[index] = _drawn[index]
		_speeds[index] = 0.0
		_behind[index] = 0.0
		_closes[index] = 0.0
	_hips_drawn = _root.transform * _hips.position
	_hips_shown = _hips_drawn
	_hips_speed = Vector2.ZERO
	_hips_behind = Vector2.ZERO
	_hips_closes = Vector2.ZERO


## Returns how far the bone at [param index] is turned. Its x axis can't tell, because a weapon that is seen
## from its other side is mirrored along it.
func _angle_of(index: int) -> float:
	return _bones[index].transform.y.angle() - PI * 0.5


## Returns how much of what the bones are behind is shown: nothing while a blow lands.
func _share(action: ActionPlayer) -> float:
	var clip: ActionClip = action.clip
	if clip == null or not clip.strikes() or action.time > clip.strike_to:
		return 1.0
	return clampf((clip.strike_from - action.time) / IS_THERE, 0.0, 1.0)
