class_name ClimbClips
extends RefCounted
## Cuts the addon's climbing animations to the ladder, wall or ledge at hand.
##
## The clips of the Character Designer climb a ladder, wall and ledge of one size. These are made
## of the same poses at the same speed, but take as many steps as it takes to get there.
##
## Like the originals, they measure in hundredths of a leg length, from where the body is when
## the first pose is reached, after [constant LEAD] seconds. x points at what is climbed.

## Time to get from any other pose into the first one.
const LEAD: float = 0.14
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
## The hanging part of the ledge clip starts here.
const HANG_FROM: float = 0.4
## The part of the wall slide clip that slides, and the part that kicks off.
const SLIDE_FROM: float = 0.5
const SLIDE_TO: float = 1.3
const KICK_FROM: float = 1.4
const KICK_TO: float = 1.5
## Time between two keys of a slide.
const SLIDE_KEY_GAP: float = 0.2
const LEAST_GAP: float = 0.001


## Returns a clip of [param count] steps of [param source], a ladder or wall clip. With
## [param from_level], both feet start at the same height; otherwise the near one is a step up.
## [param stretch] makes the steps higher or lower.
static func steps(source: ActionClip, count: int, from_level: bool, stretch: float) -> ActionClip:
	var clip: ActionClip = _start(source)
	var duration: float = step_time(source)
	var climbed: float = 0.0
	for index: int in count:
		var from: float = _step_start(source, from_level == (index % 2 == 0))
		var poses: Array[ActionKey] = _between(source, from, from + duration)
		var shift: Vector2 = Vector2(0.0, climbed - poses[0].travel.y)
		for pose: ActionKey in poses:
			if index > 0 and pose == poses[0]:
				continue
			var time: float = LEAD + index * duration + pose.time - from
			clip.keys.append(_moved(pose, time, shift, stretch))
		climbed += poses[-1].travel.y - poses[0].travel.y
	return _hold_at_end(clip)


## Returns how long one step of [param source] takes, in seconds.
static func step_time(source: ActionClip) -> float:
	return (source.loop_to - source.loop_from) * 0.5


## Returns how high one step of a ladder or wall clip is.
static func step_height(source: ActionClip) -> float:
	var poses: Array[ActionKey] = _between(source, source.loop_from, source.loop_to)
	return absf(poses[-1].travel.y - poses[0].travel.y) * 0.5


## Returns the pull-up of [param source], the ledge clip, for a body whose feet are
## [param below] under the ledge. Lower than hanging, it is the whole pull-up.
static func pull_up(source: ActionClip, below: float) -> ActionClip:
	var clip: ActionClip = _start(source)
	var poses: Array[ActionKey] = _pull_poses(source)
	while poses.size() > 2 and poses[0].travel.y - LIP.y > below:
		poses.pop_front()
	for pose: ActionKey in poses:
		var time: float = LEAD + pose.time - poses[0].time
		clip.keys.append(_moved(pose, time, -poses[0].travel))
	clip.length = clip.lead_out() + source.length - source.lead_out()
	return clip


## Returns where the body is in the first pose of [method pull_up], from the edge.
static func pull_up_start(source: ActionClip, below: float) -> Vector2:
	var poses: Array[ActionKey] = _pull_poses(source)
	while poses.size() > 2 and poses[0].travel.y - LIP.y > below:
		poses.pop_front()
	return poses[0].travel - LIP


## Returns the pull-up backward, from standing on top down to the ladder. It ends in the first
## pose of [param ladder_clip], a clip made by [method steps], [param below] under the top.
static func climb_over(source: ActionClip, ladder_clip: ActionClip, below: float) -> ActionClip:
	var clip: ActionClip = _start(source)
	var poses: Array[ActionKey] = _pull_poses(source)
	poses.reverse()
	for pose: ActionKey in poses:
		var time: float = LEAD + poses[0].time - pose.time
		clip.keys.append(_moved(pose, time, -poses[0].travel))
	var on_ladder: Vector2 = Vector2(0.0, LIP.y + below) - poses[0].travel
	var last: ActionKey = ladder_clip.keys[0]
	clip.keys.append(_moved(last, clip.lead_out() + LEAD, on_ladder - last.travel))
	return _hold_at_end(clip)


## Returns where the body stands once it is up, from the edge.
static func stand(source: ActionClip) -> Vector2:
	return source.keys[-1].travel - LIP


## Returns the hanging part of [param source], the ledge clip. It goes on until stopped.
static func hang(source: ActionClip) -> ActionClip:
	var clip: ActionClip = _start(source)
	var first: ActionKey = _between(source, HANG_FROM, source.loop_to)[0]
	for pose: ActionKey in _between(source, HANG_FROM, source.loop_to):
		clip.keys.append(_moved(pose, LEAD + pose.time - first.time, -first.travel))
	clip.loops = true
	clip.loop_from = LEAD + source.loop_from - first.time
	clip.loop_to = LEAD + source.loop_to - first.time
	return _hold_at_end(clip)


## Returns where the body is in the first pose of [method hang], from the edge.
static func hang_start(source: ActionClip) -> Vector2:
	return _between(source, HANG_FROM, source.loop_to)[0].travel - LIP


## Returns the sliding part of [param source], the wall slide clip, [param distance] down.
static func slide(source: ActionClip, distance: float) -> ActionClip:
	var clip: ActionClip = _start(source)
	var poses: Array[ActionKey] = _between(source, SLIDE_FROM, SLIDE_TO)
	var way: float = poses[-1].travel.y - poses[0].travel.y
	var duration: float = maxf(distance / way * (SLIDE_TO - SLIDE_FROM), LEAST_GAP * 2.0)
	var count: int = maxi(ceili(duration / SLIDE_KEY_GAP), 1)
	for index: int in count + 1:
		var share: float = float(index) / count
		var shift: Vector2 = Vector2(0.0, distance * share) - poses[0].travel
		clip.keys.append(_moved(poses[0], LEAD + duration * share, shift))
	return _hold_at_end(clip)


## Returns how far the wall is in front of a body that slides down it.
static func slide_ahead(source: ActionClip) -> float:
	return FACE_AHEAD - _between(source, SLIDE_FROM, SLIDE_TO)[0].travel.x


## Returns the part of [param source], the wall slide clip, that pushes off the wall.
static func kick_off(source: ActionClip) -> ActionClip:
	var clip: ActionClip = _start(source)
	var poses: Array[ActionKey] = _between(source, KICK_FROM, KICK_TO)
	for pose: ActionKey in poses:
		var time: float = LEAD * 0.5 + pose.time - poses[0].time
		clip.keys.append(_moved(pose, time, -poses[0].travel))
	clip.length = clip.lead_out() + LEAD
	return clip


## Returns when a clip made here has reached its last pose.
static func end_time(clip: ActionClip) -> float:
	return clip.keys[-2].time


static func _start(source: ActionClip) -> ActionClip:
	var clip: ActionClip = source.duplicate() as ActionClip
	clip.keys = []
	clip.loops = false
	clip.finishes_when_released = false
	return clip


## Keeps the last pose until another clip takes over.
static func _hold_at_end(clip: ActionClip) -> ActionClip:
	var last: ActionKey = clip.keys[-1].duplicate() as ActionKey
	last.time += 1.0
	clip.keys.append(last)
	clip.length = last.time + LEAD
	return clip


## Returns when a step of [param source] starts with level feet, or with the near one up. The
## repeated part of a clip is two steps, one of each.
static func _step_start(source: ActionClip, is_level: bool) -> float:
	var middle: float = source.loop_from + step_time(source)
	var first: ActionKey = _between(source, source.loop_from, middle)[0]
	var starts_level: bool = is_equal_approx(first.near_foot.y, first.far_foot.y)
	return source.loop_from if is_level == starts_level else middle


static func _pull_poses(source: ActionClip) -> Array[ActionKey]:
	return _between(source, PULL_FROM, source.lead_out())


static func _between(source: ActionClip, from: float, to: float) -> Array[ActionKey]:
	return source.keys.filter(
		func(key: ActionKey) -> bool:
			return key.time > from - LEAST_GAP and key.time < to + LEAST_GAP
	)


## Returns a copy of [param pose] at [param time], carried along by [param shift]. Heights are
## then multiplied by [param stretch].
static func _moved(pose: ActionKey, time: float, shift: Vector2, stretch: float = 1.0) -> ActionKey:
	var key: ActionKey = pose.duplicate() as ActionKey
	var size: Vector2 = Vector2(1.0, stretch)
	key.time = time
	key.travel = (pose.travel + shift) * size
	key.near_handhold = (pose.near_handhold + shift) * size
	key.far_handhold = (pose.far_handhold + shift) * size
	key.near_foot = (pose.near_foot + shift) * size
	key.far_foot = (pose.far_foot + shift) * size
	return key
