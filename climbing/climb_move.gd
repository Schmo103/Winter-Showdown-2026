class_name ClimbMove
extends RefCounted
## One climb from the first grab to the last pose: the animation, and the way of the body in it.
##
## It is put together from pieces of the addon's climbing clips, such as six steps of a ladder and
## then a pull-up, as one clip that flows from piece to piece without stopping. Places are in
## hundredths of a leg length from where the body was grabbed. x points at what is climbed.

const LEAST_GAP: float = 0.02

var clip: ActionClip
## Moments between two steps, when both hands and feet hold on, and the climb can stop.
var rests: PackedFloat32Array = []
## From this moment on the body is over the edge and free to go.
var free_from: float = INF

var _times: PackedFloat32Array = [0.0]
var _places: PackedVector2Array = [Vector2.ZERO]
var _start_speed: Vector2 = Vector2.ZERO


## Starts a climb with a body that moves at [param speed], in the same measure per second.
func _init(source: ActionClip, speed: Vector2 = Vector2.ZERO) -> void:
	clip = source.duplicate() as ActionClip
	clip.keys = []
	clip.loops = false
	clip.finishes_when_released = false
	clip.speed = 1.0
	_start_speed = speed


## Adds [param pose] of an addon clip, [param gap] seconds after the last one. What is at
## [param from] in that clip comes to [param to]. Heights are multiplied by [param stretch].
func add(pose: ActionKey, gap: float, from: Vector2, to: Vector2, stretch: float = 1.0) -> void:
	var key: ActionKey = pose.duplicate() as ActionKey
	var put: Transform2D = Transform2D(0.0, Vector2(1.0, stretch), 0.0, Vector2.ZERO)
	put.origin = to - put.basis_xform(from)
	key.time = end() + maxf(gap, LEAST_GAP)
	key.travel = put * pose.travel
	key.near_handhold = put * pose.near_handhold
	key.far_handhold = put * pose.far_handhold
	key.near_foot = put * pose.near_foot
	key.far_foot = put * pose.far_foot
	clip.keys.append(key)
	_times.append(key.time)
	_places.append(key.travel)


## Ends the clip. With [param holds], the last pose is kept until another clip takes over.
func finish(holds: bool, fade: float) -> void:
	if holds:
		var last: ActionKey = clip.keys[-1].duplicate() as ActionKey
		last.time += 60.0
		clip.keys.append(last)
	clip.length = clip.lead_out() + fade


## Returns when the last pose is reached.
func end() -> float:
	return _times[-1]


## Returns where the body is in the last pose.
func end_place() -> Vector2:
	return _places[-1]


## Returns where the body is at [param time]. It keeps the speed it was grabbed with at first.
func place_at(time: float) -> Vector2:
	if time >= end():
		return _places[-1]
	# The times are kept less exactly than [param time], so just before the end the search can
	# already find the last one.
	var index: int = clampi(_times.bsearch(time, false) - 1, 0, _times.size() - 2)
	var span: float = _times[index + 1] - _times[index]
	return Vector2(
		ActionCurve.cubic_interpolate_slopes(
			_places[index].x,
			_places[index + 1].x,
			_speed_at(index).x * span,
			_speed_at(index + 1).x * span,
			(time - _times[index]) / span
		),
		ActionCurve.cubic_interpolate_slopes(
			_places[index].y,
			_places[index + 1].y,
			_speed_at(index).y * span,
			_speed_at(index + 1).y * span,
			(time - _times[index]) / span
		)
	)


func _speed_at(index: int) -> Vector2:
	if index == 0:
		return _start_speed
	if index == _times.size() - 1:
		return Vector2.ZERO
	var before: Vector2 = _places[index] - _places[index - 1]
	var after: Vector2 = _places[index + 1] - _places[index]
	before /= _times[index] - _times[index - 1]
	after /= _times[index + 1] - _times[index]
	if index == 1:
		# The way to the first hold leads right into the climb.
		return after
	return Vector2(_calm(before.x, after.x), _calm(before.y, after.y))


## Returns a speed between two that never swings past the places around it.
func _calm(before: float, after: float) -> float:
	if before * after <= 0.0:
		return 0.0
	var limit: float = 3.0 * minf(absf(before), absf(after))
	return clampf((before + after) * 0.5, -limit, limit)
