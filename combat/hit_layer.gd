@tool
class_name HitLayer
extends MotionLayer
## Bends the body where it is hit, and lets it go limp when it dies.
##
## A blow turns the struck bone around its joint, as hard as it lands and as far from the joint
## as it lands. Springs bring everything back. While there is a [member ragdoll], the bones are
## wherever that has them. One of these belongs to one character.

## How fast the springs pull back, and how fast they come to rest.
const STIFFNESS: float = 190.0
const DAMPING: float = 15.0
## Share of the turn that the bone a limb hangs on gets too.
const PASSED_ON: float = 0.45
## How much speed of a blow, in pixels per second, turns into turning.
const TURN_PER_PUSH: float = 0.0085
const SHIFT_PER_PUSH: float = 0.3
const LARGEST_TURN: float = 0.95
const LARGEST_KICK: float = 17.0
## How a limp limb swings: how fast it falls back, how fast it comes to rest, how much of the way the
## body moves it, and how far it goes.
const LIMP_PULL: float = 60.0
const LIMP_DAMPING: float = 5.0
const LIMP_DRAG: float = 0.006
const LIMP_REACH: float = 0.9

var ragdoll: Ragdoll
## Bones that hang down and do nothing, with how far each swings from straight down and how fast.
var limp: Dictionary[StringName, Vector2] = {}
## Seconds until the body gives way to what knocked it.
var wait: float = 0.0

## Turn and turning speed of each bone that was hit.
var _turns: Dictionary[StringName, Vector2] = {}
## How far the hips are knocked aside, and how fast they move.
var _shift: Vector2 = Vector2.ZERO
var _shift_speed: Vector2 = Vector2.ZERO


## Forgets everything that hit the body.
func reset() -> void:
	ragdoll = null
	limp.clear()
	wait = 0.0
	_turns.clear()
	_shift = Vector2.ZERO
	_shift_speed = Vector2.ZERO


## Knocks [param bone] with [param push], a speed in rig space, [param lever] away from its
## joint. [param parents] are the bones it hangs on, nearest first.
func knock(bone: StringName, parents: Array[StringName], lever: Vector2, push: Vector2) -> void:
	var kick: float = clampf(lever.cross(push) * TURN_PER_PUSH, -LARGEST_KICK, LARGEST_KICK)
	_turn(bone, kick)
	for parent: StringName in parents:
		kick *= PASSED_ON
		_turn(parent, kick)
	_shift_speed += push * SHIFT_PER_PUSH


func _turn(bone: StringName, kick: float) -> void:
	_turns[bone] = _turns.get(bone, Vector2.ZERO) + Vector2(0.0, kick)


func apply(pose: Pose, context: MotionContext, _state: RefCounted) -> void:
	swing(context.delta)
	for bone: StringName in _turns:
		pose.add_rotation(bone, _turns[bone].x)
	if _shift.length_squared() > 0.001:
		pose.add_offset(&"spine", get_shift())


## Returns how far the hips are knocked aside, and how far each bone is turned.
func get_shift() -> Vector2:
	return _shift.limit_length(6.0)


func get_turns() -> Dictionary[StringName, Vector2]:
	return _turns


## Moves the springs on by [param step] seconds.
func swing(step: float) -> void:
	var delta: float = step if wait <= 0.0 else 0.0
	wait = maxf(wait - step, 0.0)
	for bone: StringName in _turns.keys():
		var turn: Vector2 = _turns[bone]
		turn.y += (-turn.x * STIFFNESS - turn.y * DAMPING) * delta
		turn.x = clampf(turn.x + turn.y * delta, -LARGEST_TURN, LARGEST_TURN)
		if absf(turn.x) < 0.002 and absf(turn.y) < 0.02:
			_turns.erase(bone)
			continue
		_turns[bone] = turn
	_shift_speed += (-_shift * STIFFNESS - _shift_speed * DAMPING) * delta
	_shift += _shift_speed * delta


## Returns whether [method finish] has something to do.
func hangs() -> bool:
	return is_instance_valid(ragdoll) or not limp.is_empty()


func finish(pose: Pose, context: MotionContext, _state: RefCounted) -> void:
	if is_instance_valid(ragdoll):
		ragdoll.pose_bones(pose, context)
	elif not limp.is_empty():
		_hang_limbs(pose, context)


## Lets [param bone] and what hangs on it go limp.
func let_hang(bone: StringName) -> void:
	if not limp.has(bone):
		limp[bone] = Vector2.ZERO


func _hang_limbs(pose: Pose, context: MotionContext) -> void:
	var turns: Dictionary[StringName, float] = {}
	for bone: BoneDefinition in context.bones_parent_first:
		var before: float = turns.get(bone.parent_name, 0.0)
		if limp.has(bone.name):
			var swing: Vector2 = limp[bone.name]
			var goal: float = clampf(context.rig_velocity.x * LIMP_DRAG, -LIMP_REACH, LIMP_REACH)
			swing.y += ((goal - swing.x) * LIMP_PULL - swing.y * LIMP_DAMPING) * context.delta
			swing.x = clampf(swing.x + swing.y * context.delta, -LIMP_REACH, LIMP_REACH)
			limp[bone.name] = swing
			pose.rotations[bone.name] = swing.x - before - bone.rest_rotation
			pose.offsets.erase(bone.name)
		turns[bone.name] = before + bone.rest_rotation + pose.get_rotation(bone.name)
