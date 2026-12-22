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

var _kinds: Dictionary[StringName, Kind] = {}
## The clips as they are played, for the drawn ones that need changing.
var _prepared: Dictionary[ActionClip, ActionClip] = {}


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
		return prepare(definition.find_action(KICK))
	var known: AttackSet = find_set(definition)
	if known == null or not _has_any(definition.get_weapon_actions(), ActionClip.Kind.ATTACK):
		return null
	match kind:
		Kind.OVERHEAD:
			return prepare(_own(definition, known.overhead), known.overhead_windup)
		Kind.UNDERHAND:
			return prepare(_own(definition, known.underhand), 0.0, known.underhand_rate)
	return prepare(_own(definition, known.thrust), 0.0, known.thrust_rate)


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


## Returns [param clip] so that the mouse aims it as much as [member mouse_aim] says, starting
## [param windup] seconds later than drawn and going [param rate] times as fast. The same clip
## always gives the same copy.
func prepare(clip: ActionClip, windup: float = 0.0, rate: float = 1.0) -> ActionClip:
	if clip == null:
		return clip
	if _prepared.has(clip):
		return _prepared[clip]
	# A copy, because every character shares the saved clip.
	var changed: ActionClip = clip.duplicate() as ActionClip
	var keys: Array[ActionKey] = []
	for key: ActionKey in clip.keys:
		var later: ActionKey = key.duplicate() as ActionKey
		later.time += windup
		keys.append(later)
	changed.keys = keys
	# A block is not turned. [AimLayer] moves it up and down.
	var is_blow: bool = clip.kind == ActionClip.Kind.ATTACK
	changed.aiming = clip.aiming * mouse_aim if is_blow else 0.0
	changed.speed *= rate
	changed.length += windup
	changed.next_from += windup
	changed.strike_from += windup
	changed.strike_to += windup
	_prepared[clip] = changed
	_prepared[changed] = changed
	return changed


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
