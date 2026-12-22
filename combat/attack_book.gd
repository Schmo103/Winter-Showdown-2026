class_name AttackBook
extends Resource
## Which clips are the thrust, the overhead, the underhand and the low guard of every weapon.
##
## A weapon that has no such blow of its own borrows one that suits it from another.

## The button alone decides which of these a blow is.
enum Kind { THRUST, OVERHEAD, UNDERHAND, KICK }

const KICK: StringName = &"kick"

## By the file name of the WeaponStyle.
@export var weapons: Dictionary[StringName, AttackSet] = {}
@export var bare_hands: AttackSet
## The low guard of everyone who carries a shield.
@export var shield_low_guard: ActionClip
## How much the mouse aims blows. At 1 they go right where it is. At 0 each goes the way it is
## drawn and the mouse only decides which way the fighter faces.
@export_range(0.0, 1.0, 0.01) var mouse_aim: float = 1.0
## Seconds from the button to the start of the strike, for a thrust, an overhead, an underhand
## and a kick. The same for every character, times [member AttackSet.heft].
@export var start_times: Vector4 = Vector4(0.11, 0.2, 0.13, 0.15)
## Seconds from the end of the strike until the next blow can start.
@export var end_times: Vector4 = Vector4(0.07, 0.12, 0.09, 0.15)

var _kinds: Dictionary[StringName, Kind] = {}
## The clips as they are played, for the drawn ones that need changing.
var _prepared: Dictionary[ActionClip, Dictionary] = {}
var _made: Dictionary[ActionClip, bool] = {}


## Returns the attacks of [param definition], whatever it holds. Null for an unknown weapon.
func find_set(definition: CharacterDefinition) -> AttackSet:
	if definition.weapon == null:
		return bare_hands
	var file: String = definition.weapon.resource_path.get_file()
	return weapons.get(StringName(file.get_basename()))


## Returns the blow of [param kind] that [param definition] can strike now, or null if it has
## lost the arm for it.
func find_attack(definition: CharacterDefinition, kind: Kind) -> ActionClip:
	if kind == Kind.KICK:
		return prepare(definition.find_action(KICK), kind)
	var known: AttackSet = find_set(definition)
	if known == null or not _has_any(definition.get_weapon_actions(), ActionClip.Kind.ATTACK):
		return null
	match kind:
		Kind.OVERHEAD:
			return prepare(_own(definition, known.overhead), kind, known.heft)
		Kind.UNDERHAND:
			return prepare(_own(definition, known.underhand), kind, known.heft)
	return prepare(_own(definition, known.thrust), kind, known.heft)


## Returns how [param definition] blocks now, with its shield if it has one. Null if it cannot.
func find_guard(definition: CharacterDefinition) -> ActionClip:
	for clip: ActionClip in definition.get_shield_actions() + definition.get_weapon_actions():
		if clip.kind == ActionClip.Kind.DEFENSE:
			return prepare(clip)
	return null


## Returns the pose that the guard of [param definition] goes to when it is held low.
func find_low_guard(definition: CharacterDefinition) -> ActionClip:
	if _has_any(definition.get_shield_actions(), ActionClip.Kind.DEFENSE):
		return shield_low_guard
	var known: AttackSet = find_set(definition)
	return known.low_guard if known != null else null


## Returns what kind of attack [param clip] is. Those that are not listed count as thrusts.
func kind_of(clip: ActionClip) -> Kind:
	_read_ids()
	return _kinds.get(clip.id, Kind.THRUST) if clip != null else Kind.THRUST


## Returns [param clip] so that the mouse aims it as much as [member mouse_aim] says. A blow of
## [param kind] starts and ends in the times above, times [param heft]; the strike itself stays
## as it was drawn. The same clip always gives the same copy.
func prepare(clip: ActionClip, kind: int = -1, heft: float = 1.0) -> ActionClip:
	if clip == null:
		return clip
	if _made.has(clip):
		return clip
	var known: Dictionary = _prepared.get_or_add(clip, {})
	var key: Vector2 = Vector2(kind, heft)
	if known.has(key):
		return known[key]
	# A copy, because every character shares the saved clip.
	var changed: ActionClip = clip.duplicate() as ActionClip
	# A block is not turned. [AimLayer] moves it up and down.
	var is_blow: bool = clip.kind == ActionClip.Kind.ATTACK
	changed.aiming = clip.aiming * mouse_aim if is_blow else 0.0
	if is_blow and kind >= 0 and clip.strikes():
		_retime(clip, changed, start_times[kind] * heft, end_times[kind] * heft)
	known[key] = changed
	_made[changed] = true
	return changed


## Makes what comes before and after the strike of [param clip] last [param start] and
## [param end] seconds.
func _retime(clip: ActionClip, changed: ActionClip, start: float, end: float) -> void:
	var free_from: float = clip.next_from if clip.next_from > 0.0 else clip.length
	var first: float = start / clip.strike_from
	var last: float = end / maxf(free_from - clip.strike_to, 0.01)
	var moved: Callable = func(time: float) -> float:
		var time_left: float = maxf(time - clip.strike_to, 0.0) * last
		var strike: float = clampf(time, clip.strike_from, clip.strike_to) - clip.strike_from
		return minf(time, clip.strike_from) * first + strike / clip.speed + time_left
	var keys: Array[ActionKey] = []
	for key: ActionKey in clip.keys:
		var other: ActionKey = key.duplicate() as ActionKey
		other.time = moved.call(key.time)
		keys.append(other)
	changed.keys = keys
	changed.speed = 1.0
	changed.length = moved.call(clip.length)
	changed.next_from = moved.call(free_from)
	changed.strike_from = start
	changed.strike_to = moved.call(clip.strike_to)


func _own(definition: CharacterDefinition, clip: ActionClip) -> ActionClip:
	if clip == null:
		return null
	var own: ActionClip = definition.find_own_action(clip.id)
	return own if own != null else clip


func _has_any(clips: Array[ActionClip], kind: ActionClip.Kind) -> bool:
	return clips.any(func(clip: ActionClip) -> bool: return clip.kind == kind)


func _read_ids() -> void:
	if not _kinds.is_empty():
		return
	_kinds[KICK] = Kind.KICK
	for known: AttackSet in weapons.values() + [bare_hands]:
		_kinds[known.thrust.id] = Kind.THRUST
		_kinds[known.overhead.id] = Kind.OVERHEAD
		_kinds[known.underhand.id] = Kind.UNDERHAND
