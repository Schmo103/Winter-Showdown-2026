class_name ClimbClips
extends RefCounted
## Puts pieces of the addon's climbing clips together for the ladder, wall or ledge at hand.
##
## Each function adds a piece to a [ClimbMove]. A rate says how much faster than drawn it plays.

## Height of one step in the original ladder clips, which is one rung.
const RUNG: float = 33.0
## How high the upper hand holds on in between two steps.
const HAND_HEIGHT: float = 198.0
## How far in front of the body the middle of a ladder is, and the face of a wall or ledge.
const LADDER_AHEAD: float = 40.0
const FACE_AHEAD: float = 46.0
## The edge of the ledge in the original clip.
const LIP: Vector2 = Vector2(46.0, -290.0)
## From this moment of the ledge clip on, the body pulls itself up.
const PULL_FROM: float = 1.6
## The hanging part of the ledge clip.
const HANG_FROM: float = 0.52
## The sliding part of the wall slide clip, and the part that kicks off.
const SLIDE_FROM: float = 0.5
const SLIDE_TO: float = 1.3
const KICK_FROM: float = 1.4
const KICK_TO: float = 1.5
## Time between two keys of a slide.
const SLIDE_KEY_GAP: float = 0.1
const CLOSE: float = 0.001


## Adds [param count] steps of [param source], a ladder or wall clip, from [param place]. With
## [param from_level], both feet start at the same height; otherwise the near one is a step up.
## [param stretch] makes the steps higher or lower.
static func add_steps(
	move: ClimbMove,
	source: ActionClip,
	place: Vector2,
	count: int,
	from_level: bool,
	stretch: float,
	rate: float,
	lead: float
) -> void:
	var duration: float = step_time(source)
	var here: Vector2 = place
	for index: int in count:
		var from: float = _step_start(source, from_level == (index % 2 == 0))
		var poses: Array[ActionKey] = _between(source, from, from + duration)
		for number: int in poses.size():
			var gap: float = lead
			if number > 0:
				gap = (poses[number].time - poses[number - 1].time) / rate
			elif index > 0:
				continue
			move.add(poses[number], gap, poses[0].travel, here, stretch)
		if index == 0:
			move.rests.append(move.end() - duration / rate)
		here = move.end_place()
		move.rests.append(move.end())


## Adds the pull-up of [param source], the ledge clip, onto [param edge]. The poses that are
## lower than the body is now are left out.
static func add_pull_up(
	move: ClimbMove, source: ActionClip, edge: Vector2, rate: float, lead: float
) -> void:
	var here: float = move.end_place().y
	var poses: Array[ActionKey] = _between(source, PULL_FROM, source.lead_out())
	while poses.size() > 3 and poses[0].travel.y - LIP.y + edge.y > here:
		poses.pop_front()
	for number: int in poses.size():
		var gap: float = lead
		if number > 0:
			gap = (poses[number].time - poses[number - 1].time) / rate
		move.add(poses[number], gap, LIP, edge)
		if is_inf(move.free_from) and poses[number].travel.y <= LIP.y:
			move.free_from = move.end()


## Adds the pull-up backward: from standing on top of [param edge] down to hanging below.
static func add_climb_over(
	move: ClimbMove, source: ActionClip, edge: Vector2, rate: float, lead: float
) -> void:
	var poses: Array[ActionKey] = _between(source, PULL_FROM, source.lead_out())
	poses.reverse()
	for number: int in poses.size():
		var gap: float = lead
		if number > 0:
			gap = (poses[number - 1].time - poses[number].time) / rate
		move.add(poses[number], gap, LIP, edge)


## Adds the hanging part of [param source], the ledge clip. It goes on until something else
## starts.
static func add_hang(move: ClimbMove, source: ActionClip, edge: Vector2, lead: float) -> void:
	var poses: Array[ActionKey] = _between(source, HANG_FROM, source.loop_to)
	for number: int in poses.size():
		var gap: float = lead if number == 0 else poses[number].time - poses[number - 1].time
		move.add(poses[number], gap, LIP, edge)
		if is_equal_approx(poses[number].time, source.loop_from):
			move.clip.loop_from = move.end()
	move.clip.loop_to = move.end()
	move.clip.loops = true


## Adds the sliding part of [param source], the wall slide clip, from [param place] to
## [param distance] further down.
static func add_slide(
	move: ClimbMove, source: ActionClip, place: Vector2, distance: float, rate: float, lead: float
) -> void:
	var poses: Array[ActionKey] = _between(source, SLIDE_FROM, SLIDE_TO)
	var way: float = poses[-1].travel.y - poses[0].travel.y
	var duration: float = distance / way * (SLIDE_TO - SLIDE_FROM) / rate
	var count: int = maxi(ceili(duration / SLIDE_KEY_GAP), 1)
	for index: int in count + 1:
		var here: Vector2 = place + Vector2(0.0, distance * index / count)
		move.add(poses[0], lead if index == 0 else duration / count, poses[0].travel, here)


## Adds the part of [param source], the wall slide clip, that pushes off the wall.
static func add_kick(move: ClimbMove, source: ActionClip, rate: float, lead: float) -> void:
	var poses: Array[ActionKey] = _between(source, KICK_FROM, KICK_TO)
	for number: int in poses.size():
		var gap: float = lead
		if number > 0:
			gap = (poses[number].time - poses[number - 1].time) / rate
		move.add(poses[number], gap, poses[0].travel, Vector2.ZERO)


## Returns how long one step of [param source] takes, in seconds.
static func step_time(source: ActionClip) -> float:
	return (source.loop_to - source.loop_from) * 0.5


## Returns how high one step of a ladder or wall clip is.
static func step_height(source: ActionClip) -> float:
	var poses: Array[ActionKey] = _between(source, source.loop_from, source.loop_to)
	return absf(poses[-1].travel.y - poses[0].travel.y) * 0.5


## Returns where the body stands once it is up, from the edge.
static func stand(source: ActionClip) -> Vector2:
	return source.keys[-1].travel - LIP


## Returns how far the wall is in front of a body that slides down it.
static func slide_ahead(source: ActionClip) -> float:
	return FACE_AHEAD - _between(source, SLIDE_FROM, SLIDE_TO)[0].travel.x


## Returns when a step of [param source] starts with level feet, or with the near one up. The
## repeated part of a clip is two steps, one of each.
static func _step_start(source: ActionClip, is_level: bool) -> float:
	var middle: float = source.loop_from + step_time(source)
	var first: ActionKey = _between(source, source.loop_from, middle)[0]
	var starts_level: bool = is_equal_approx(first.near_foot.y, first.far_foot.y)
	return source.loop_from if is_level == starts_level else middle


static func _between(source: ActionClip, from: float, to: float) -> Array[ActionKey]:
	return source.keys.filter(
		func(key: ActionKey) -> bool: return key.time > from - CLOSE and key.time < to + CLOSE
	)
