class_name StickAim
extends RefCounted
## Turns the right stick of a gamepad into a place to aim at, as the mouse gives one.
##
## Up is the head, the middle the torso and down the legs, and everything between them is there too.
## Sideways turns the fighter. A stick that is left alone aims at the torso of the nearest opponent.

## How far the stick has to go to a side to turn the fighter, and up or down to get to the head or
## the feet.
const TURNS_FROM: float = 0.35
const FULL_HEIGHT: float = 0.75
const SLACK: float = 0.12
## An opponent up to this far away is faced and aimed at, in pixels, and one at most this much
## higher or lower.
const NOTICES: float = 330.0
const NOTICES_ABOVE: float = 130.0
## How far away it aims when nobody is there, in pixels, and the nearest it aims to the middle of the
## fighter.
const STRAIGHT_AHEAD: float = 90.0
const NEAREST: float = 30.0

## The side it faces: 1 for right, -1 for left.
var _side: float = 1.0


func face(side: float) -> void:
	_side = side


## Returns where [param fighter] aims with the right stick at [param stick], in world space.
func find(fighter: FighterController, body: FighterBody, stick: Vector2) -> Vector2:
	var here: Vector2 = fighter.global_position
	var wanted: float = signf(stick.x) if absf(stick.x) >= TURNS_FROM else 0.0
	var target: FighterBody = _find_opponent(body, wanted)
	var locked: FighterBody = body.lock.target
	if is_instance_valid(locked):
		# The other side only counts if there is someone to fight.
		var near: FighterBody = null
		if wanted * LockOn.side_of(body, locked) < 0.0:
			near = body.lock.find_near(body, wanted, body.rules.lock_ends_at)
		target = near if near != null else locked
		var side: float = LockOn.side_of(body, target)
		_side = side if side != 0.0 else _side
	else:
		_turn(fighter, target, stick, body.lock.is_off)
	var rules: CombatRules = body.rules
	var pushed: float = maxf(absf(stick.y) - SLACK, 0.0) / (FULL_HEIGHT - SLACK)
	var goal: float = rules.low_guard_at if stick.y > 0.0 else rules.high_guard_at
	var height: float = lerpf(rules.guard_at, goal, minf(pushed, 1.0))
	var unit: float = body.character.get_leg_length() * body.get_size()
	if target == null or (target.character.global_position.x - here.x) * _side <= 0.0:
		return here + Vector2(_side * STRAIGHT_AHEAD, -height * unit)
	var there: Vector2 = target.character.global_position
	var away: float = maxf(absf(there.x - here.x), NEAREST)
	if fighter.pad.is_pressed(ControlLayout.GUARD):
		# A block covers the fighter's own body.
		return Vector2(here.x + _side * away, here.y - height * unit)
	# Someone who crouches or lies there is still aimed at.
	var span: Vector2 = AutoRange.span_of(target)
	var y: float = clampf(there.y - height * unit, span.x, span.y)
	return Vector2(here.x + _side * away, y)


## Someone who let go turns the way they walk, too.
func _turn(
	fighter: FighterController, target: FighterBody, stick: Vector2, is_off: bool
) -> void:
	var steering: float = signf(fighter.get_move_direction())
	if absf(stick.x) >= TURNS_FROM:
		_side = signf(stick.x)
	elif steering != 0.0 and (
		target == null or is_off or fighter.pad.is_pressed(ControlLayout.RUN)
	):
		_side = steering
	elif target != null and not is_off:
		var gap: float = target.character.global_position.x - fighter.global_position.x
		_side = signf(gap) if absf(gap) > PlatformerController2D.POINTER_MARGIN else _side


## Returns the nearest opponent, before all others one on [param side] if that is not 0.
func _find_opponent(body: FighterBody, side: float) -> FighterBody:
	var here: Vector2 = body.character.global_position
	var best: FighterBody = null
	var nearest: float = INF
	for node: Node in body.get_tree().get_nodes_in_group(FighterBody.GROUP):
		var other: FighterBody = node as FighterBody
		if not body.is_against(other) or other.is_dead():
			continue
		var gap: Vector2 = other.character.global_position - here
		if absf(gap.y) > NOTICES_ABOVE or absf(gap.x) >= NOTICES:
			continue
		var away: float = absf(gap.x)
		if side != 0.0 and not _is_on_side(body, other, side):
			away += NOTICES
		if away < nearest:
			nearest = away
			best = other
	return best


## Returns whether there is someone to fight on [param side].
func has_opponent(body: FighterBody, side: float) -> bool:
	var target: FighterBody = _find_opponent(body, side)
	return target != null and _is_on_side(body, target, side)


func _is_on_side(body: FighterBody, other: FighterBody, side: float) -> bool:
	return (other.character.global_position.x - body.character.global_position.x) * side > 0.0
