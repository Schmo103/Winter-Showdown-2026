@tool
class_name StanceLayer
extends MotionLayer
## Holds a block low, in the middle or high, and anywhere between them while the hands move from one
## to another.
##
## The clip of the block stays the same one. This adds what sets the pose of the other stance apart
## from it, so it goes right before the [ActionLayer]. One of these belongs to one character.

## A weapon that turns further than this in a block is whirled, and goes on whirling in all stances.
const WHIRLS_FROM: float = 180.0
const WEAPON_CHANNELS: Array[int] = [
	ActionFrame.WEAPON_ANGLE, ActionFrame.WEAPON_ROLL, ActionFrame.WEAPON_TILT
]

var rules: CombatRules
var definition: CharacterDefinition
## Height of the hands, in leg lengths above the ground.
var height: float = 0.0

## What sets the low and the high pose of [member _clip] apart from it.
var _clip: ActionClip
var _lower: PackedFloat32Array = []
var _higher: PackedFloat32Array = []
## The pose as the clip has it, and as this layer left it. A clip that is held still keeps the
## latter.
var _drawn: PackedFloat32Array = []
var _shown: PackedFloat32Array = []


func apply(_pose: Pose, context: MotionContext, _state: RefCounted) -> void:
	var clip: ActionClip = context.action.clip
	if clip == null or rules == null or clip.kind != ActionClip.Kind.DEFENSE:
		return
	if clip != _clip:
		_clip = clip
		_lower = _difference(clip, GuardStance.Id.LOW)
		_higher = _difference(clip, GuardStance.Id.HIGH)
	if _lower.is_empty() or _higher.is_empty():
		return
	var frame: ActionFrame = context.action.frame
	if frame.values != _shown:
		_drawn = frame.values.duplicate()
	var down: float = 1.0 - smoothstep(rules.low_guard_at, rules.guard_at, height)
	var up: float = smoothstep(rules.guard_at, rules.high_guard_at, height)
	_shown = _drawn.duplicate()
	for channel: int in ActionFrame.TRAVEL_X:
		_shown[channel] += _lower[channel] * down + _higher[channel] * up
	frame.values = _shown.duplicate()


func _difference(clip: ActionClip, stance: GuardStance.Id) -> PackedFloat32Array:
	var other: ActionClip = rules.attacks.find_stance(definition, stance)
	if other == null:
		return []
	var is_whirled: bool = absf(clip.keys[-1].weapon_angle - clip.keys[0].weapon_angle) > WHIRLS_FROM
	var from: PackedFloat32Array = ActionFrame.read_key(clip.keys[0])
	var to: PackedFloat32Array = ActionFrame.read_key(other.keys[0])
	for channel: int in to.size():
		to[channel] -= from[channel]
		if is_whirled and channel in WEAPON_CHANNELS:
			to[channel] = 0.0
	return to
