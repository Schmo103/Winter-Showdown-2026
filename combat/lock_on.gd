class_name LockOn
extends RefCounted
## Keeps a player facing whoever they fight. Someone who is locked on can't turn away to run: they back
## off at a walk, roll or dash, or let go with a button first.
##
## It locks on by itself when an opponent in front is near, or when the player strikes at one. It ends
## when the two are far enough apart, on different levels, or one is dead. After letting go it stays off
## until the player strikes at someone, presses the button again or gets away.
##
## Aiming to the other side while an opponent is near there changes to that one. [CombatRules] has the
## distances. [FighterBody] calls [method step] once per tick.

## Opponents higher or lower than this are not fought, in pixels, and one this near to the middle of the
## fighter is on neither side.
const LEVEL_WITH: float = 90.0
const NO_SIDE: float = 12.0

## Whom the player faces, or null.
var target: FighterBody
## True after the player let go.
var is_off: bool = false


func reset() -> void:
	target = null
	is_off = false


## [param button] says whether the button was just pressed, and [param aim_side] to which side the
## player aims, 0 for neither.
func step(body: FighterBody, button: bool, aim_side: float) -> void:
	var rules: CombatRules = body.rules
	if target != null and not _can_keep(body, target):
		target = null
	var nearest: FighterBody = find_near(body, 0.0, rules.lock_ends_at)
	if nearest == null:
		is_off = false
		return
	if button:
		is_off = target != null
		target = null if is_off else nearest
		return
	if is_off:
		return
	if target == null:
		target = find_near(body, body.character.get_facing(), rules.locks_at)
	elif aim_side * side_of(body, target) < 0.0:
		var other: FighterBody = find_near(body, aim_side, rules.lock_ends_at)
		target = other if other != null else target


## The player strikes at [param other], so this is a fight.
func strike_at(body: FighterBody, other: FighterBody) -> void:
	if _can_keep(body, other):
		target = other
		is_off = false


## Returns the nearest opponent within [param distance] on [param side], or on any for 0.
func find_near(body: FighterBody, side: float, distance: float) -> FighterBody:
	var best: FighterBody = null
	var nearest: float = distance * body.get_size()
	for node: Node in body.get_tree().get_nodes_in_group(FighterBody.GROUP):
		var other: FighterBody = node as FighterBody
		if not body.is_against(other) or not _is_level(body, other):
			continue
		var away: float = absf(_gap(body, other).x)
		if away <= nearest and (side == 0.0 or side_of(body, other) * side > 0.0):
			nearest = away
			best = other
	return best


## Returns the side of [param body] that [param other] is on, or 0 if they are in the same place.
static func side_of(body: FighterBody, other: FighterBody) -> float:
	var gap: float = _gap(body, other).x
	return signf(gap) if absf(gap) > NO_SIDE else 0.0


func _can_keep(body: FighterBody, other: FighterBody) -> bool:
	if not is_instance_valid(other) or not other.is_inside_tree() or not body.is_against(other):
		return false
	var most: float = body.rules.lock_ends_at * body.get_size()
	return _is_level(body, other) and absf(_gap(body, other).x) <= most


func _is_level(body: FighterBody, other: FighterBody) -> bool:
	if body.is_dead() or other.is_dead():
		return false
	return absf(_gap(body, other).y) <= LEVEL_WITH * body.get_size()


static func _gap(body: FighterBody, other: FighterBody) -> Vector2:
	return other.character.global_position - body.character.global_position
