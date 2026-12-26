class_name AttackBook
extends Resource
## Which clips are the blows and the guards of every weapon.

## The button alone decides which of these a blow is. A block is none, but combos can begin with one.
enum Kind { THRUST, OVERHEAD, UNDERHAND, KICK, BLOCK }

const KICK: StringName = &"kick"
## Written into [member CharacterDefinition.disabled_actions] of a fighter who has lost the arm that holds
## the weapon, and the other one.
const NO_WEAPON_ARM: StringName = &"no_weapon_arm"
const NO_OFF_ARM: StringName = &"no_off_arm"
## From when to when the weapon hangs in the air before a blow, as shares of the wind-up.
const HANGS: Vector2 = Vector2(0.42, 0.88)
## A clip with this many keys before its strike is left as it is drawn.
const OWN_WIND_UP: int = 3
## How far it goes on back meanwhile: the weapon, the hand and the torso, in degrees.
const DRIFTS: Vector3 = Vector3(16.0, 10.0, 4.0)
## Share of its drawn time that what is drawn between there and the strike takes.
const SWINGS_FASTER: float = 0.9
## How far the hips sink back meanwhile, in hundredths of a leg length, and how much further the
## chest turns away.
const COILS: Vector2 = Vector2(-4.0, 3.0)
const COILS_CHEST: float = 1.15
## A thrust gets drawn back at most this much slower than it is drawn. Any time that is left goes to
## the slow end of its wind-up, so that others see it early and the thrust itself stays quick.
const DRAWS_BACK_SLOWER: float = 1.3
## How far away a kick meets someone and how far it reaches with its step, in character pixels, how high it
## lands, in leg lengths, and how much sooner it comes in a combo, as in [DrawnBlow].
const KICK_MEETS_AT: float = 92.0
const KICK_REACH: float = 130.0
const KICK_HITS_AT: float = 1.0
const KICK_FOLLOWS_IN: float = 0.5

## By the names that [method WeaponShape.name_of] gives.
@export var weapons: Dictionary[StringName, AttackSet] = {}
@export var bare_hands: AttackSet
## How much the mouse aims blows. At 1 they go right where it is. At 0 each goes the way it is
## drawn and the mouse only decides which way the fighter faces.
@export_range(0.0, 1.0, 0.01) var mouse_aim: float = 1.0
## Added to the wind-up of every blow, kicks too, in seconds. All of it is spent drawing back, so that
## others see the blow coming.
@export_range(0.0, 1.0, 0.01, "suffix:s") var more_prep: float = 0.2
## Seconds from the button to the start of a kick at someone who has just kicked, see
## [method FighterBody.kick_back].
@export_range(0.05, 1.0, 0.01, "suffix:s") var kick_back_time: float = 0.17
## Seconds from the button to the start of a kick, and from the end of it until the next blow.
@export var kick_times: Vector2 = Vector2(0.19, 0.15)
## Poses of a block with a shield.
@export var shield_low_guard: ActionClip
@export var shield_mid_guard: ActionClip
@export var shield_high_guard: ActionClip

var _kinds: Dictionary[StringName, Kind] = {}
var _drawn: Dictionary[StringName, DrawnBlow] = {}
## For each blow the ones that go on from it in a combo, by [DrawnBlow].
var _follow_ups: Dictionary[ActionClip, Dictionary] = {}
var _linked: Dictionary[ActionClip, bool] = {}
var _kicks: Dictionary[ActionClip, DrawnBlow] = {}
## By the id of their first clip, which links into them keep.
var _finishers: Dictionary[StringName, Finisher] = {}
## The clips as they are played, for the drawn ones that need changing.
var _prepared: Dictionary[ActionClip, Dictionary] = {}
var _made: Dictionary[ActionClip, bool] = {}
## The blows of the fists, struck with the other one.
var _other_hand: Dictionary[ActionClip, ActionClip] = {}
var _other_blows: Dictionary[DrawnBlow, DrawnBlow] = {}


## Returns whether [param definition] fights without a weapon, or has lost it with the arm.
static func is_bare(definition: CharacterDefinition) -> bool:
	return definition.weapon == null or definition.disabled_actions.has(NO_WEAPON_ARM)


## Returns whether [param definition] has only the other arm left to punch and block with.
static func uses_off_arm(definition: CharacterDefinition) -> bool:
	return definition.disabled_actions.has(NO_WEAPON_ARM)


## Returns whether [param definition] has no arm left.
static func has_no_arms(definition: CharacterDefinition) -> bool:
	var off: Array[StringName] = definition.disabled_actions
	return off.has(NO_WEAPON_ARM) and off.has(NO_OFF_ARM)


## Returns the attacks of [param definition], whatever it holds. Null for an unknown weapon.
func find_set(definition: CharacterDefinition) -> AttackSet:
	if is_bare(definition):
		return bare_hands
	return weapons.get(WeaponShape.name_of(definition))


## Returns the blow of [param kind] that [param definition] can strike now, or null if it has
## lost the arm for it.
func find_attack(definition: CharacterDefinition, kind: Kind) -> ActionClip:
	if kind == Kind.KICK:
		return prepare(definition.find_action(KICK), kind, kick_times + Vector2(more_prep, 0.0))
	var known: AttackSet = find_set(definition)
	if known == null or has_no_arms(definition):
		return null
	match kind:
		Kind.OVERHEAD:
			return _in_hand(definition, known.overhead, kind, _times(known, 1))
		Kind.UNDERHAND:
			return _in_hand(definition, known.underhand, kind, _times(known, 2))
	return _in_hand(definition, known.thrust, kind, _times(known, 0))


## Returns the quick kick of someone who was just kicked, or null if they can't kick.
func find_kick_back(definition: CharacterDefinition) -> ActionClip:
	return prepare(definition.find_action(KICK), Kind.KICK, Vector2(kick_back_time, kick_times.y))


## Returns the drawn blow of [param kind] that [param definition] strikes on the ground, a light one at
## [param zone], or null.
func pick_drawn(
	definition: CharacterDefinition, kind: Kind, zone: GuardStance.Id = GuardStance.Id.MID
) -> DrawnBlow:
	var known: AttackSet = find_set(definition) if definition != null else null
	if known == null or known.lights.is_empty():
		return null
	if kind == Kind.KICK:
		return _find_kick(definition)
	if has_no_arms(definition):
		# Only the kicks are left.
		zone = GuardStance.Id.LOW
		if kind == Kind.OVERHEAD:
			kind = Kind.UNDERHAND
	var blow: DrawnBlow = null
	match kind:
		Kind.OVERHEAD:
			blow = known.heavy_up
		Kind.UNDERHAND:
			blow = known.heavy_down
		Kind.THRUST:
			blow = known.lights[zone]
	return _with_off_arm(blow) if uses_off_arm(definition) else blow


## Returns the kick of [param definition] with the numbers of a drawn blow, or null if it can't kick.
func _find_kick(definition: CharacterDefinition) -> DrawnBlow:
	var clip: ActionClip = find_attack(definition, Kind.KICK)
	if clip != null and not _kicks.has(clip):
		var blow: DrawnBlow = DrawnBlow.new()
		blow.clip = clip
		blow.stabs = true
		blow.lands_at = clip.strike_from
		blow.meets_at = KICK_MEETS_AT
		blow.reach = KICK_REACH
		blow.hits_at = KICK_HITS_AT
		blow.follows_in = KICK_FOLLOWS_IN
		_kicks[clip] = blow
	return _kicks.get(clip)


## Returns the combo of [param definition] that begins with [param kind], or null.
func find_combo(definition: CharacterDefinition, kind: Kind) -> WeaponCombo:
	var known: AttackSet = find_set(definition) if definition != null else null
	if known == null or known.lights.is_empty():
		return null
	for combo: WeaponCombo in known.combos:
		if combo.buttons[0] == kind:
			return combo
	return null


## Returns the finisher that [param clip] begins, or null.
func find_finisher(clip: ActionClip) -> Finisher:
	_read_ids()
	return _finishers.get(clip.id) if clip != null else null


## Returns the drawn blow that [param clip] is, or null.
func find_drawn(clip: ActionClip) -> DrawnBlow:
	_read_ids()
	return _drawn.get(clip.id) if clip != null else null


## Returns which part of the body [param clip] is drawn for, or [param otherwise] for one that goes where the
## mouse is.
func zone_of(
	definition: CharacterDefinition, clip: ActionClip, otherwise: GuardStance.Id
) -> GuardStance.Id:
	var known: AttackSet = find_set(definition)
	var place: int = known.find_light(find_drawn(clip)) if known != null else -1
	return place as GuardStance.Id if place >= 0 else otherwise


## Returns the clip of [param blow] for right after [param before], see [ComboLink]. The same two always
## give the same copy.
func find_follow_up(before: ActionClip, blow: DrawnBlow) -> ActionClip:
	var links: Dictionary = _follow_ups.get_or_add(before, {})
	if not links.has(blow):
		links[blow] = ComboLink.draw(before, blow)
		_linked[links[blow]] = true
	return links[blow]


## Returns the first clip of [param finisher] for right after [param before].
func find_link(before: ActionClip, finisher: Finisher) -> ActionClip:
	var links: Dictionary = _follow_ups.get_or_add(before, {})
	if not links.has(finisher):
		links[finisher] = ComboLink.draw_into(before, finisher)
		_linked[links[finisher]] = true
	return links[finisher]


## Returns whether [param clip] is a blow that follows another one.
func follows(clip: ActionClip) -> bool:
	return _linked.has(clip)


## Returns how [param definition] blocks now, with its shield if it has one. Null if it cannot.
func find_guard(definition: CharacterDefinition) -> ActionClip:
	return find_stance(definition, GuardStance.Id.MID)


## Returns the pose of [param definition] in the guard [param stance], or null if it cannot block.
func find_stance(definition: CharacterDefinition, stance: GuardStance.Id) -> ActionClip:
	if _has_any(definition.get_shield_actions(), ActionClip.Kind.DEFENSE):
		return prepare([shield_low_guard, shield_mid_guard, shield_high_guard][stance])
	var known: AttackSet = find_set(definition)
	if known == null or has_no_arms(definition):
		return null
	return _in_hand(definition, [known.low_guard, known.mid_guard, known.high_guard][stance], -1)


## Returns what kind of attack [param clip] is. Those that are not listed count as thrusts.
func kind_of(clip: ActionClip) -> Kind:
	_read_ids()
	return _kinds.get(clip.id, Kind.THRUST) if clip != null else Kind.THRUST


## Returns whether [param clip] is a light attack that [param definition] does as a flat swipe or a cut.
func is_swipe(definition: CharacterDefinition, clip: ActionClip) -> bool:
	var known: AttackSet = find_set(definition)
	if kind_of(clip) != Kind.THRUST:
		return false
	var drawn: DrawnBlow = find_drawn(clip)
	return not drawn.stabs if drawn != null else known != null and known.swipes


## Returns whether a blow of [param kind] is a heavy one, which takes longer and hits harder.
static func is_heavy(kind: int) -> bool:
	return kind == Kind.OVERHEAD or kind == Kind.UNDERHAND


## Returns [param clip] so that the mouse aims it as much as [member mouse_aim] says. A blow of
## [param kind] starts and ends in [param times]; the strike itself stays as it was drawn. The same
## clip always gives the same copy.
func prepare(clip: ActionClip, kind: int = -1, times: Vector2 = Vector2.ZERO) -> ActionClip:
	if clip == null:
		return clip
	if _made.has(clip):
		return clip
	var known: Dictionary = _prepared.get_or_add(clip, {})
	var key: Vector3 = Vector3(kind, times.x, times.y)
	if known.has(key):
		return known[key]
	# A copy, because every character shares the saved clip.
	var changed: ActionClip = clip.duplicate() as ActionClip
	# A block is not turned. [GuardLayer] brings it to its stance.
	var is_blow: bool = clip.kind == ActionClip.Kind.ATTACK
	changed.aiming = clip.aiming * mouse_aim if is_blow else 0.0
	if kind == Kind.KICK:
		# It goes for the belly. Aimed at the feet it would pass between the legs.
		changed.aiming = 0.0
	if is_blow and kind >= 0 and clip.strikes():
		_retime(clip, changed, times.x, times.y)
	known[key] = changed
	_made[changed] = true
	return changed


## Makes what comes before the strike of [param clip] last [param start] seconds, and what comes
## between it and the next blow [param end] seconds. The way back to the stance after that stays as
## it was drawn.
func _retime(clip: ActionClip, changed: ActionClip, start: float, end: float) -> void:
	var free_from: float = maxf(clip.next_from if clip.next_from > 0.0 else clip.length, clip.strike_to)
	var first: float = start / clip.strike_from
	var last: float = free_from - clip.strike_to
	var moved: Callable = func(time: float) -> float:
		var strike: float = clampf(time, clip.strike_from, clip.strike_to) - clip.strike_from
		var before: float = minf(time, clip.strike_from) * first + strike / clip.speed
		if time >= free_from and time > clip.strike_to:
			return before + end + (time - free_from) / clip.speed
		return before + maxf(time - clip.strike_to, 0.0) / maxf(last, 0.001) * end
	var keys: Array[ActionKey] = []
	for key: ActionKey in clip.keys:
		var other: ActionKey = key.duplicate() as ActionKey
		other.time = moved.call(key.time)
		keys.append(other)
	if not _draws_wind_up(clip):
		_hang(keys, start, moved.call(clip.strike_to))
	elif kind_of(clip) == Kind.THRUST and first > 1.0:
		_wait_drawn_back(keys, first, start, moved.call(clip.strike_to))
	changed.keys = keys
	changed.speed = 1.0
	changed.length = moved.call(clip.length)
	changed.next_from = start + (clip.strike_to - clip.strike_from) / clip.speed + end
	changed.strike_from = start
	changed.strike_to = moved.call(clip.strike_to)


## Returns whether [param clip] has the slow end of its wind-up drawn already.
func _draws_wind_up(clip: ActionClip) -> bool:
	var before: int = 0
	for key: ActionKey in clip.keys:
		if key.time < clip.strike_from:
			before += 1
	return before >= OWN_WIND_UP


## Lets the weapon get to where it is drawn back to sooner. From there it goes on back a little and
## slower, until it strikes. That is what others see the blow coming by, and it never stands still.
## The time until the strike stays the same.
func _hang(keys: Array[ActionKey], start: float, strike_to: float) -> void:
	var back: int = _furthest_back(keys, start, strike_to)
	if back < 0:
		return
	var from: float = keys[back].time
	var until: float = minf(start * HANGS.y, start - (start - from) * SWINGS_FASTER)
	var toward: ActionKey = keys[mini(back + 1, keys.size() - 1)]
	var hang: ActionKey = keys[back].duplicate() as ActionKey
	hang.time = until
	_draw_back_more(hang, toward)
	var faster: float = minf(start * HANGS.x, until * 0.75) / from
	for index: int in range(back + 1, keys.size()):
		if keys[index].time < start:
			keys[index].time = lerpf(until, start, inverse_lerp(from, start, keys[index].time))
	for index: int in back + 1:
		keys[index].time *= faster
	keys.insert(back + 1, hang)


## Takes [param key] a little further back, away from [param toward], which comes after it.
func _draw_back_more(key: ActionKey, toward: ActionKey) -> void:
	key.hips += COILS
	key.chest_turn = clampf(key.chest_turn * COILS_CHEST, -1.0, 1.0)
	key.torso += clampf(key.torso - toward.torso, -DRIFTS.z, DRIFTS.z)
	key.weapon_angle += clampf(key.weapon_angle - toward.weapon_angle, -DRIFTS.x, DRIFTS.x)
	key.near_arm.x += clampf(key.near_arm.x - toward.near_arm.x, -DRIFTS.y, DRIFTS.y)


## Gives the time that [param keys] were stretched by to the slow end of the wind-up that is drawn
## in them. They were made [param slower] times as long up to [param start].
func _wait_drawn_back(
	keys: Array[ActionKey], slower: float, start: float, strike_to: float
) -> void:
	var back: int = _furthest_back(keys, start, strike_to)
	if back < 1:
		return
	var from: float = keys[back - 1].time
	var until: float = keys[back].time
	_draw_back_more(keys[back], keys[mini(back + 1, keys.size() - 1)])
	var new_from: float = from / slower * minf(slower, DRAWS_BACK_SLOWER)
	var new_until: float = start - (start - until) / slower
	for key: ActionKey in keys:
		if key.time >= start:
			break
		if key.time <= from:
			key.time *= new_from / from
		elif key.time <= until:
			key.time = remap(key.time, from, until, new_from, new_until)
		else:
			key.time = start - (start - key.time) / slower


## Returns the key before the strike from which the weapon has the longest way to go, or -1.
func _furthest_back(keys: Array[ActionKey], start: float, strike_to: float) -> int:
	var end: ActionKey = keys[0]
	for key: ActionKey in keys:
		if key.time <= strike_to:
			end = key
	var best: int = -1
	var longest: float = -1.0
	for index: int in keys.size():
		if keys[index].time > start:
			break
		var way: float = absf(end.weapon_angle - keys[index].weapon_angle)
		way += _hand_of(end).distance_to(_hand_of(keys[index]))
		if way >= longest:
			longest = way
			best = index
	return best


func _hand_of(key: ActionKey) -> Vector2:
	return Vector2.from_angle(deg_to_rad(key.near_arm.x)) * key.near_arm.y


func _times(known: AttackSet, kind: int) -> Vector2:
	return Vector2(known.start_times[kind] + more_prep, known.end_times[kind])


## Returns [param clip] as [param definition] plays it, with the arm that is left. See [method prepare].
func _in_hand(
	definition: CharacterDefinition, clip: ActionClip, kind: int, times: Vector2 = Vector2.ZERO
) -> ActionClip:
	var ready: ActionClip = prepare(_own(definition, clip), kind, times)
	return _switch_arms(ready) if uses_off_arm(definition) else ready


func _with_off_arm(blow: DrawnBlow) -> DrawnBlow:
	if not _other_blows.has(blow):
		var other: DrawnBlow = blow.duplicate() as DrawnBlow
		other.clip = _switch_arms(blow.clip)
		_other_blows[blow] = other
	return _other_blows[blow]


## Returns [param clip] with the arms the other way around. The same clip always gives the same copy.
func _switch_arms(clip: ActionClip) -> ActionClip:
	if clip == null or _other_hand.has(clip):
		return _other_hand.get(clip)
	var changed: ActionClip = clip.duplicate() as ActionClip
	var keys: Array[ActionKey] = []
	for key: ActionKey in clip.keys:
		var other: ActionKey = key.duplicate() as ActionKey
		other.near_arm = key.far_arm
		other.far_arm = key.near_arm
		if clip.strikes_with == ActionClip.Striker.NEAR_HAND:
			# The other shoulder goes along with the fist.
			other.chest_turn = -key.chest_turn
		keys.append(other)
	changed.keys = keys
	if clip.strikes_with == ActionClip.Striker.NEAR_HAND:
		changed.strikes_with = ActionClip.Striker.FAR_HAND
	_other_hand[clip] = changed
	_made[changed] = true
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
		for blow: DrawnBlow in known.lights:
			_drawn[blow.clip.id] = blow
			_kinds[blow.clip.id] = Kind.THRUST
		if not known.lights.is_empty():
			_drawn[known.heavy_up.clip.id] = known.heavy_up
			_kinds[known.heavy_up.clip.id] = Kind.OVERHEAD
			_drawn[known.heavy_down.clip.id] = known.heavy_down
			_kinds[known.heavy_down.clip.id] = Kind.UNDERHAND
		for combo: WeaponCombo in known.combos:
			_read_finisher(combo.finisher, combo.buttons[-1])


## A finisher counts as a blow of [param kind], the last button of its combo, whatever it does.
func _read_finisher(finisher: Finisher, kind: Kind) -> void:
	if finisher == null:
		return
	_finishers[finisher.clip.id] = finisher
	for clip: ActionClip in finisher.get_clips():
		var blow: DrawnBlow = DrawnBlow.new()
		blow.clip = clip
		blow.stabs = finisher.stabs
		blow.lands_at = finisher.catches_at
		blow.reach = finisher.reach
		_drawn[clip.id] = blow
		_kinds[clip.id] = kind
