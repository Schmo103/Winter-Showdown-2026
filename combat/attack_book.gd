class_name AttackBook
extends Resource
## Which clips are the slash, the overhead and the thrust of every weapon.
##
## A weapon that has no such blow of its own borrows one that suits it from another.

enum Kind { SLASH, OVERHEAD, THRUST }

const LISTS: Array[StringName] = [&"slash", &"overhead", &"thrust"]

## By the file name of the WeaponStyle.
@export var weapons: Dictionary[StringName, AttackSet] = {}
@export var bare_hands: AttackSet

var _kinds: Dictionary[StringName, Kind] = {}
## The clips as they are played, for the drawn ones that need changing.
var _prepared: Dictionary[ActionClip, ActionClip] = {}


## Returns the attacks of [param definition], whatever it holds.
func find_set(definition: CharacterDefinition) -> AttackSet:
	if definition.weapon == null:
		return bare_hands
	var file: String = definition.weapon.resource_path.get_file()
	return weapons.get(StringName(file.get_basename()))


## Returns the blows of [param kind] that [param definition] can strike now, in the order of the
## combo. Empty if it lost the arm for them.
func find_clips(definition: CharacterDefinition, kind: Kind) -> Array[ActionClip]:
	var clips: Array[ActionClip] = []
	var known: AttackSet = find_set(definition)
	if known == null or not _can_attack(definition):
		return clips
	for clip: ActionClip in known.get(LISTS[kind]) as Array[ActionClip]:
		var own: ActionClip = definition.find_own_action(clip.id)
		clips.append(_prepare(own if own != null else clip, kind, known))
	return clips


## Returns what kind of attack [param clip] is. Kicks and the like count as slashes.
func kind_of(clip: ActionClip) -> Kind:
	if _kinds.is_empty():
		for known: AttackSet in weapons.values() + [bare_hands]:
			for kind: Kind in Kind.values():
				for listed: ActionClip in known.get(LISTS[kind]) as Array[ActionClip]:
					_kinds[listed.id] = kind
	return _kinds.get(clip.id, Kind.SLASH)


func _can_attack(definition: CharacterDefinition) -> bool:
	return definition.get_weapon_actions().any(
		func(clip: ActionClip) -> bool: return clip.kind == ActionClip.Kind.ATTACK
	)


## Returns [param clip] so that it follows the aim all the way, raised longer if it is an
## overhead.
func _prepare(clip: ActionClip, kind: Kind, known: AttackSet) -> ActionClip:
	var extra: float = known.overhead_windup if kind == Kind.OVERHEAD else 0.0
	if extra <= 0.0 and clip.aiming >= 1.0:
		return clip
	if _prepared.has(clip):
		return _prepared[clip]
	# A copy, because every character shares the saved clip.
	var changed: ActionClip = clip.duplicate() as ActionClip
	var keys: Array[ActionKey] = []
	for key: ActionKey in clip.keys:
		var later: ActionKey = key.duplicate() as ActionKey
		later.time += extra
		keys.append(later)
	changed.keys = keys
	changed.aiming = 1.0
	changed.length += extra
	changed.next_from += extra
	changed.strike_from += extra
	changed.strike_to += extra
	_prepared[clip] = changed
	return changed
