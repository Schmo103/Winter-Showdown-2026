class_name AutoRange
extends RefCounted
## Finds how far away a blow goes, so that the mouse only has to say which way and how high.
##
## It lands on whoever stands on the side of the mouse, at the height of the mouse. A thrust snaps to
## the head, the torso or the legs, see [method snap]. Without anyone near, it goes toward the mouse as far as the weapon
## reaches with a small step. The long lunge is only for someone who can't be reached without it.
## [CombatRules] can turn this off.

## Someone up to this much further away than the weapon reaches is still struck at.
const NOTICES: float = 1.25
## How far above the head or below the feet the mouse may be and still count, and how deep a swing
## goes in, in character pixels.
const HEIGHT_ROOM: float = 12.0
const BITE: float = 4.0
## A high thrust goes this far above the middle of the head, in leg lengths, or a heavy weapon would touch
## the shoulders first.
const HEAD_ROOM: float = 0.12
## How far from the middle of a fighter their body is looked for, and in what steps, in character
## pixels.
const HALF_WIDTH: float = 44.0
const STEP: float = 2.0
## The mouse this close to the middle of the fighter does not turn them, in character pixels.
const OWN_WIDTH: float = 6.0

## See [method _zones_without_arms].
static var _armless: Array[BodyZone] = []


## Returns where a blow of [param body] lands for a mouse at [param mouse], both in world space. If it
## [param is_chasing] someone who runs, only the height of the mouse counts. One that [param snaps] may
## pass over whoever ducks.
static func find(
	body: FighterBody,
	mouse: Vector2,
	is_heavy: bool,
	is_chasing: bool = false,
	snaps: bool = false
) -> Vector2:
	var target: FighterBody = find_target(body, mouse)
	var shoulder: Vector2 = body.get_shoulder()
	var place: Vector2 = mouse
	if target != null:
		if snaps and mouse.y < span_of(target).x:
			place = Vector2(target.character.global_position.x, mouse.y)
		else:
			place = place_on(
				target, mouse, body.character.global_position.x, is_heavy, is_chasing
			)
	var way: Vector2 = place - shoulder
	if way.is_zero_approx():
		way = Vector2(body.character.get_facing(), 0.0)
	if target == null:
		return shoulder + way.normalized() * body.get_easy_reach()
	return shoulder + way.limit_length(body.get_reach())


## Returns which part of the body a thrust with the mouse at [param mouse] is for: the high, the middle
## or the low one of [param target], or for null of someone who stands where [param body] does.
static func pick_zone(body: FighterBody, target: FighterBody, mouse: Vector2) -> GuardStance.Id:
	var who: FighterBody = target if target != null else body
	return GuardStance.at(who.height_of(mouse), -1, body.rules)


## Returns [param mouse] at the height where a thrust at [param zone] goes. A high one goes where the head
## of someone who stands is, so it passes over whoever ducks. The others look for the torso and the
## legs, below the head of someone who ducks.
static func snap(
	body: FighterBody, target: FighterBody, mouse: Vector2, zone: GuardStance.Id
) -> Vector2:
	var who: FighterBody = target if target != null else body
	var unit: float = who.character.get_leg_length() * who.get_size()
	var feet: float = who.character.global_position.y
	var height: float = GuardStance.thrust_height_of(zone, body.rules)
	if target == null:
		return Vector2(mouse.x, feet - height * unit)
	if zone == GuardStance.Id.HIGH:
		if target.is_ducked():
			height = body.rules.top_at
		elif target.vitals.has(BodyZone.Id.HEAD):
			height = target.height_of(target.get_zone_place(BodyZone.Id.HEAD)) + HEAD_ROOM
	elif zone == GuardStance.Id.MID and target.vitals.has(BodyZone.Id.TORSO):
		height = minf(height, target.height_of(target.get_zone_place(BodyZone.Id.TORSO)))
	return Vector2(target.character.global_position.x, feet - height * unit)


## Returns the nearest one a blow could be meant for, or null. They can be [param within] so many pixels, if
## that is more than usual.
static func find_target(body: FighterBody, mouse: Vector2, within: float = 0.0) -> FighterBody:
	var here: float = body.character.global_position.x
	var side: float = signf(mouse.x - here)
	if absf(mouse.x - here) < OWN_WIDTH * body.get_size():
		side = body.character.get_facing()
	var shoulder: Vector2 = body.get_shoulder()
	var best: FighterBody = null
	var nearest: float = maxf(maxf(body.get_reach(), body.get_strike_reach()) * NOTICES, within)
	for node: Node in body.get_tree().get_nodes_in_group(FighterBody.GROUP):
		var other: FighterBody = node as FighterBody
		if not body.is_against(other) or other.is_dead():
			continue
		var there: Vector2 = other.character.global_position
		var away: float = shoulder.distance_to(Vector2(there.x, mouse.y))
		if (there.x - here) * side <= 0.0 or away >= nearest:
			continue
		var span: Vector2 = span_of(other)
		# Someone who ducks can still be aimed at where their head was.
		var unit: float = other.character.get_leg_length() * other.get_size()
		span.x = minf(span.x, there.y - body.rules.top_at * unit)
		var room: float = HEIGHT_ROOM * other.get_size()
		if mouse.y < span.x - room or mouse.y > span.y + room:
			continue
		nearest = away
		best = other
	return best


## Returns the place on [param target] at the height of [param mouse]. A swing from [param from]
## lands on the front of them, or it would run into what is above or below.
static func place_on(
	target: FighterBody, mouse: Vector2, from: float, is_heavy: bool, is_chasing: bool = false
) -> Vector2:
	if not is_heavy and not is_chasing and target.find_zone_at(mouse, 2.0) != null:
		return mouse
	var size: float = target.get_size()
	var span: Vector2 = span_of(target)
	var height: float = clampf(mouse.y, span.x + BITE * size, span.y - BITE * size)
	var middle: float = target.character.global_position.x
	var way: float = 1.0 if middle >= from else -1.0
	var lines: Array[PackedVector2Array] = []
	var reaches: PackedFloat32Array = []
	for zone: BodyZone in _parts_of(target):
		lines.append(target.get_zone_line(zone))
		reaches.append(zone.radius * size)
	var front: float = INF
	var back: float = INF
	var off: float = -HALF_WIDTH
	while off <= HALF_WIDTH:
		var x: float = middle + way * off * size
		if _is_on(lines, reaches, Vector2(x, height)):
			front = x if front == INF else front
			back = x
		elif front != INF:
			break
		off += STEP
	if front == INF:
		return Vector2(middle, height)
	if is_heavy and is_chasing and mouse.y > (span.x + span.y) * 0.5:
		# Legs that run are never long where they were.
		return Vector2(middle, height)
	if is_heavy:
		return Vector2(front + way * minf(BITE * size, absf(back - front)), height)
	return Vector2((front + back) * 0.5, height)


## Arms swing about too much to be what a blow is meant for, unless the mouse is on them.
static func _parts_of(target: FighterBody) -> Array[BodyZone]:
	var parts: Array[BodyZone] = []
	for zone: BodyZone in _zones_without_arms():
		if not target.get_zone_line(zone).is_empty():
			parts.append(zone)
	return parts


static func _zones_without_arms() -> Array[BodyZone]:
	if _armless.is_empty():
		for zone: BodyZone in BodyZone.all():
			if zone.id not in BodyZone.WEAPON_ARM and zone.id not in BodyZone.SHIELD_ARM:
				_armless.append(zone)
	return _armless


## Returns whether [param point] is no further from one of [param lines] than its reach.
static func _is_on(
	lines: Array[PackedVector2Array], reaches: PackedFloat32Array, point: Vector2
) -> bool:
	for index: int in lines.size():
		var line: PackedVector2Array = lines[index]
		var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(point, line[0], line[1])
		if nearest.distance_to(point) <= reaches[index]:
			return true
	return false


## Returns the top and the bottom of [param target] in world space.
static func span_of(target: FighterBody) -> Vector2:
	var span: Vector2 = Vector2(INF, -INF)
	var size: float = target.get_size()
	for zone: BodyZone in _zones_without_arms():
		var radius: float = zone.radius * size
		for point: Vector2 in target.get_zone_line(zone):
			span = Vector2(minf(span.x, point.y - radius), maxf(span.y, point.y + radius))
	return span
