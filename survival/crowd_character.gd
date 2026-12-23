@tool
class_name CrowdCharacter
extends DamageableCharacter
## The drawing of one enemy of many. Moving the bones is most of what a fighter costs, so while the
## computer can't keep up it moves them only every other tick, but never in a blow or while it falls.
## The body itself still moves every tick.

## True while time has to be saved. [Crowd] sets it for all enemies at once.
static var saves_time: bool = false

## Set for half of the enemies, so that they take turns.
var rests_first: bool = false

var _owed: float = 0.0


func _physics_process(delta: float) -> void:
	_owed += delta
	var is_its_turn: bool = (Engine.get_physics_frames() % 2 == 0) == rests_first
	if saves_time and is_its_turn and _owed <= delta * 1.5 and _can_wait():
		return
	super(_owed)
	_owed = 0.0


func _can_wait() -> bool:
	if _rebuild_queued or recoil.is_stopped() or hit_layer == null:
		return false
	if hit_layer.ragdoll != null:
		return hit_layer.ragdoll._time > Ragdoll.LIMP_TIME
	var clip: ActionClip = get_action()
	return clip == null or clip.kind == ActionClip.Kind.DEFENSE
