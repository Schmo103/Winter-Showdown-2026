class_name ClimbControls
extends Node
## Lets a [PlatformerController2D] climb ladders, walls and ledges with the character's own
## climbing animations.
##
## Put it beside the character, under the body. Moving about without climbing is left to the
## controller. While climbing, the animation says where the body goes and nothing is in its way.
##
## Hold up to climb: at a ladder, or while steering into a wall or toward a ledge. Let go to
## hold still on a ladder or a ledge and to slide down a wall. Down climbs down, also from the
## top of a ladder. Jump leaves.

enum State { NONE, LADDER, WALL, SLIDE, HANG, PULL_UP, CLIMB_OVER, KICK_OFF }

const LADDER_UP: StringName = &"ladder_up"
const LADDER_DOWN: StringName = &"ladder_down"
const WALL_CLIMB: StringName = &"wall_climb"
const WALL_SLIDE: StringName = &"wall_slide"
const LEDGE_CLIMB: StringName = &"ledge_climb"
## How far the feet may be above or below the end of a ladder to use it.
const LADDER_SLACK: float = 4.0
## The lowest and highest ledge to pull up onto, in hundredths of a leg length above the feet.
const LEDGE_HEIGHTS: Vector2 = Vector2(70.0, 245.0)
## Pixels between two rungs. A ladder that is no multiple of it gets slightly closer or wider ones.
const LADDER_RUNG_GAP: float = 16.0
## How far up a wall without an edge is climbed at most in one go, in pixels.
const WALL_LOOKAHEAD: float = 800.0
## A wall is at least this high, in the same measure.
const WALL_HEIGHT: float = 150.0
## Rising faster than this, in pixels per second, a body does not grab anything.
const FASTEST_RISE: float = 60.0

@export var character: ProceduralCharacter2D
## When false, buttons are ignored, as if none were pressed.
@export var input_enabled: bool = true
## How fast the climbing animations play, and with them the climbing. 1 is as drawn.
@export_range(0.5, 4.0, 0.05) var climb_speed: float = 1.0
## How far away a ladder, wall or edge can be grabbed, in pixels from the middle of the body.
@export var reach: float = 26.0
## Time after letting go before anything can be grabbed again.
@export_range(0.0, 1.0, 0.01, "suffix:s") var regrab_time: float = 0.25

@export_group("Input actions")
@export var up_action: StringName = &"climb_up"
@export var down_action: StringName = &"move_down"
@export var leave_action: StringName = &"climb_leave"

## What the body does now.
var state: State = State.NONE
## Side the climbed thing is on, 1 or -1.
var side: float = 1.0
## The ladder being climbed.
var ladder: Rect2 = Rect2()
## Rung the feet were at when the clip started, counted from the bottom.
var rung: int = 0
## 1 while the ladder clip goes up, -1 while it goes down.
var way: int = 1
## The edge at the top of a wall or ladder, or INF if there is nothing to get onto.
var edge: Vector2 = Vector2.INF
## The face of the wall.
var face: float = 0.0
## Where the body was grabbed, and where the clip takes it from there.
var grabbed_at: Vector2 = Vector2.ZERO
var anchor: Vector2 = Vector2.ZERO

var _clip: ActionClip
var _finder: ClimbFinder
var _mask: int = 0
var _regrab_left: float = 0.0
## True from a climb until up is let go, so that one press does not start the next climb.
var _is_up_used: bool = false

@onready var _body: PlatformerController2D = get_parent() as PlatformerController2D


func _ready() -> void:
	# Decides before the controller moves the body.
	process_physics_priority = -5
	(
		InputDefaults
		. add(
			up_action,
			[
				InputDefaults.key(KEY_W),
				InputDefaults.key(KEY_UP),
				InputDefaults.stick(JOY_AXIS_LEFT_Y, -1.0),
			],
			0.5
		)
	)
	InputDefaults.add(leave_action, [InputDefaults.key(KEY_SPACE), InputDefaults.pad(JOY_BUTTON_A)])
	if character == null:
		character = ProceduralCharacter2D.find_near(self)
	if _body == null or character == null:
		push_warning("%s: needs a PlatformerController2D with a character." % name)
		set_physics_process(false)
		return
	_mask = _body.collision_mask
	_finder = ClimbFinder.new(_body)
	character.rebuilt.connect(let_go)


func _physics_process(delta: float) -> void:
	_regrab_left -= delta
	_is_up_used = _is_up_used and _held(up_action)
	if state == State.NONE:
		if _regrab_left <= 0.0 and character.can_act():
			_look_for_hold()
	elif character.get_action() != _clip or not character.is_action_moving_body():
		_on_clip_left()
	else:
		_climb(delta)
	if state != State.NONE:
		_ease_to_anchor(delta)


## Returns whether the body is on a ladder, wall or ledge.
func is_climbing() -> bool:
	return state != State.NONE


## Lets go of whatever is being climbed.
func let_go() -> void:
	if state == State.NONE:
		return
	if character.get_action() == _clip:
		character.stop_action()
	_end()


func _look_for_hold() -> void:
	if character.definition == null:
		return
	var on_floor: bool = _body.is_on_floor()
	var starts_up: bool = _just_pressed(up_action) or (_held(up_action) and not on_floor)
	if on_floor and _just_pressed(down_action) and _grab_ladder_top():
		return
	if not starts_up or _is_up_used or (not on_floor and _body.velocity.y < -FASTEST_RISE):
		return
	if _grab_ladder():
		return
	var steering: float = signf(_body.get_move_direction())
	if steering != 0.0 and not _grab_ledge(steering, on_floor):
		_grab_wall(steering)


func _climb(delta: float) -> void:
	if state == State.KICK_OFF or state == State.PULL_UP:
		return
	if _just_pressed(leave_action):
		_leap_off()
		return
	match state:
		State.LADDER:
			_climb_ladder(delta)
		State.CLIMB_OVER:
			if _has_arrived():
				_step_on_ladder(-1)
		State.WALL:
			_climb_wall()
		State.SLIDE:
			_slide_down()
		State.HANG:
			_hang()


#region Ladders
func _grab_ladder() -> bool:
	var found: Rect2 = _finder.find_ladder(reach, LADDER_SLACK)
	var feet: Vector2 = _body.global_position
	if not found.has_area() or feet.y < found.position.y + LADDER_SLACK * 2.0:
		return false
	if not _has_clips([LADDER_UP, LADDER_DOWN, LEDGE_CLIMB]):
		return false
	ladder = found
	side = _side_of_ladder(signf(found.get_center().x - feet.x))
	rung = clampi(roundi((found.end.y - feet.y) / _rung_gap()), 0, _top_rung())
	_step_on_ladder(1)
	return true


## Climbs down over the edge at the top of a ladder.
func _grab_ladder_top() -> bool:
	var found: Rect2 = _finder.find_ladder(reach, LADDER_SLACK)
	var feet: Vector2 = _body.global_position
	if not found.has_area() or feet.y > found.position.y + LADDER_SLACK:
		return false
	if not _has_clips([LADDER_UP, LADDER_DOWN, LEDGE_CLIMB]):
		return false
	ladder = found
	side = _side_of_ladder(signf(feet.x - found.get_center().x))
	rung = _top_rung()
	var source: ActionClip = _source(LEDGE_CLIMB)
	var down: ActionClip = _ladder_steps(-1, 1)
	var below: float = (_rung_place(rung).y - ladder.position.y) / _unit()
	var start: Vector2 = _ladder_edge() + _to_world(ClimbClips.stand(source))
	_play(State.CLIMB_OVER, ClimbClips.climb_over(source, down, below), start)
	return true


## Climbs on from the rung the feet are at, up for 1 and down for -1.
func _step_on_ladder(new_way: int) -> void:
	way = new_way
	var count: int = _top_rung() - rung if way > 0 else rung
	if count > 0:
		_play(State.LADDER, _ladder_steps(way, count), _rung_place(rung))
	elif way > 0:
		_pull_up(_ladder_edge())
	else:
		let_go()


func _climb_ladder(delta: float) -> void:
	var duration: float = ClimbClips.step_time(_source(LADDER_UP if way > 0 else LADDER_DOWN))
	var climbed: float = (character.get_action_time() - ClimbClips.LEAD) / duration
	var next: float = climbed + delta * _clip.speed / duration
	# Only between two steps are both hands and feet on a rung.
	var is_between: bool = climbed >= 0.0 and (floorf(next) > floorf(climbed) or climbed == 0.0)
	is_between = is_between or _has_arrived()
	if not is_between:
		return
	var wanted: int = int(_held(up_action)) - int(_held(down_action))
	var here: int = rung + way * roundi(climbed)
	var is_last: bool = _has_arrived() or here == (_top_rung() if way > 0 else 0)
	if wanted == way and not is_last:
		return
	if is_last:
		here = _top_rung() if way > 0 else 0
	if is_last and way < 0 and wanted <= 0:
		let_go()
		return
	if wanted == 0 or (is_last and wanted == way and not _can_get_off()):
		character.pause_action(delta * 1.5)
		return
	rung = here
	_step_on_ladder(wanted)


func _can_get_off() -> bool:
	var place: Vector2 = _ladder_edge() + _to_world(ClimbClips.stand(_source(LEDGE_CLIMB)))
	return _finder.has_floor(place) and _finder.has_room(place)


## Returns the side to climb a ladder toward: the one with a floor at the top, and
## [param wanted] if both or none have.
func _side_of_ladder(wanted: float) -> float:
	var first: float = wanted if wanted != 0.0 else float(character.get_facing())
	for choice: float in [first, -first]:
		side = choice
		if _can_get_off():
			return choice
	return first


func _ladder_steps(new_way: int, count: int) -> ActionClip:
	var source: ActionClip = _source(LADDER_UP if new_way > 0 else LADDER_DOWN)
	return ClimbClips.steps(source, count, rung % 2 == 0, _rung_gap() / _unit() / ClimbClips.RUNG)


## Returns the highest rung for the feet, from where the hands hold the last one.
func _top_rung() -> int:
	return maxi(_rung_count() - roundi(ClimbClips.HAND_HEIGHT / ClimbClips.RUNG), 0)


func _rung_count() -> int:
	return maxi(roundi(ladder.size.y / LADDER_RUNG_GAP), 1)


## Returns the distance between two rungs in pixels, made to fit the ladder exactly.
func _rung_gap() -> float:
	return ladder.size.y / _rung_count()


## Returns where the body is with its feet at rung [param index].
func _rung_place(index: int) -> Vector2:
	var x: float = ladder.get_center().x - side * ClimbClips.LADDER_AHEAD * _unit()
	return Vector2(x, ladder.end.y - index * _rung_gap())


## Returns where the edge of the ledge clip goes at the top of the ladder.
func _ladder_edge() -> Vector2:
	var ahead: float = ClimbClips.FACE_AHEAD - ClimbClips.LADDER_AHEAD
	return Vector2(ladder.get_center().x + side * ahead * _unit(), ladder.position.y)


#endregion


#region Walls and ledges
func _grab_wall(steering: float) -> bool:
	if not _has_clips([WALL_CLIMB, WALL_SLIDE, LEDGE_CLIMB]):
		return false
	var found: float = _finder.find_wall(steering, reach, WALL_HEIGHT * _unit())
	if is_nan(found):
		return false
	side = steering
	face = found
	var top: float = _finder.find_wall_top(face, side)
	edge = Vector2(face, _body.global_position.y - top) if top > 0.0 else Vector2.INF
	if edge != Vector2.INF and not _has_room_on(edge):
		edge = Vector2.INF
	return _climb_up_wall()


func _climb_up_wall() -> bool:
	var source: ActionClip = _source(WALL_CLIMB)
	var step: float = ClimbClips.step_height(source)
	var feet: float = _body.global_position.y
	# Without an edge to reach, it goes on as far as the head has room.
	var most: float = _finder.room_above(WALL_LOOKAHEAD) / _unit()
	var stretch: float = 1.0
	var count: int = floori(most / step)
	if edge != Vector2.INF:
		var height: float = (feet - edge.y) / _unit() - ClimbClips.HAND_HEIGHT
		count = roundi(height / step)
		if count > 0:
			stretch = height / (count * step)
		else:
			_pull_up(edge)
			return true
	if count <= 0:
		return false
	var place: Vector2 = Vector2(face - side * ClimbClips.FACE_AHEAD * _unit(), feet)
	_play(State.WALL, ClimbClips.steps(source, count, true, stretch), place)
	return true


func _climb_wall() -> void:
	if _is_steering_away():
		let_go()
	elif not _held(up_action):
		_start_slide()
	elif _has_arrived():
		if edge != Vector2.INF:
			_pull_up(edge)
		else:
			_start_slide()


func _start_slide() -> void:
	var source: ActionClip = _source(WALL_SLIDE)
	var feet: float = _body.global_position.y
	var distance: float = _finder.wall_below(
		face, side, _finder.floor_below(ClimbFinder.TALLEST_WALL)
	)
	if distance < LADDER_SLACK:
		let_go()
		return
	var place: Vector2 = Vector2(face - side * ClimbClips.slide_ahead(source) * _unit(), feet)
	_play(State.SLIDE, ClimbClips.slide(source, distance / _unit()), place)


func _slide_down() -> void:
	if _is_steering_away() or _has_arrived():
		let_go()
	elif _held(up_action) and not _climb_up_wall():
		return


func _grab_ledge(steering: float, on_floor: bool) -> bool:
	if not _has_clips([LEDGE_CLIMB]):
		return false
	var heights: Vector2 = LEDGE_HEIGHTS * _unit()
	var found: Vector2 = _finder.find_ledge(steering, reach, heights.x, heights.y)
	if found == Vector2.INF or not _has_room_on(found, steering):
		return false
	# From the floor, platforms are for jumping onto; only solid blocks are climbed.
	if (
		on_floor
		and is_nan(_finder.find_wall(steering, reach, _body.global_position.y - found.y - 6.0))
	):
		return false
	side = steering
	edge = found
	if (_body.global_position.y - edge.y) / _unit() < ClimbClips.HAND_HEIGHT:
		_pull_up(edge)
		return true
	var source: ActionClip = _source(LEDGE_CLIMB)
	_play(State.HANG, ClimbClips.hang(source), edge + _to_world(ClimbClips.hang_start(source)))
	return true


func _pull_up(onto: Vector2) -> void:
	edge = onto
	var source: ActionClip = _source(LEDGE_CLIMB)
	var below: float = (_body.global_position.y - onto.y) / _unit()
	var start: Vector2 = onto + _to_world(ClimbClips.pull_up_start(source, below))
	_play(State.PULL_UP, ClimbClips.pull_up(source, below), start)


func _hang() -> void:
	if _held(down_action) or _is_steering_away():
		let_go()
	elif _held(up_action) and character.get_action_time() > _clip.loop_from:
		_pull_up(edge)


func _has_room_on(place: Vector2, toward: float = side) -> bool:
	var stand: Vector2 = ClimbClips.stand(_source(LEDGE_CLIMB)) * _unit()
	return _finder.has_room(place + Vector2(stand.x * toward, stand.y))


#endregion


#region Leaving
func _leap_off() -> void:
	if state == State.WALL or state == State.SLIDE:
		_play(State.KICK_OFF, ClimbClips.kick_off(_source(WALL_SLIDE)), _body.global_position)
		return
	var steering: float = _body.get_move_direction()
	let_go()
	_body.velocity.x = steering * _body.movement.walk_speed
	_body.jump()


## Called once the clip has played to its end, or something else took its place.
func _on_clip_left() -> void:
	var kicked_off: bool = state == State.KICK_OFF and character.get_action() == _clip
	_end()
	if kicked_off:
		_body.velocity.x = -side * _body.movement.run_speed
		_body.jump()


func _end() -> void:
	state = State.NONE
	_clip = null
	_regrab_left = regrab_time
	_is_up_used = true
	_body.collision_mask = _mask
	_body.velocity = Vector2.ZERO


#endregion


func _play(new_state: State, clip: ActionClip, place: Vector2) -> void:
	state = new_state
	_clip = clip
	_clip.speed *= climb_speed
	grabbed_at = _body.global_position
	anchor = place
	# The body passes edges and one-way floors that its box would catch on.
	_body.collision_mask = 0
	character.play_action(_clip, side)


## Brings the body to where the clip starts, while it takes on the first pose.
func _ease_to_anchor(delta: float) -> void:
	var time: float = character.get_action_time()
	if time < _clip.lead_in():
		var share: float = smoothstep(0.0, _clip.lead_in(), time + delta * _clip.speed)
		_body.global_position = grabbed_at.lerp(anchor, share)


## Returns whether the last pose is reached within this frame.
func _has_arrived() -> bool:
	var next: float = character.get_action_time() + get_physics_process_delta_time() * _clip.speed
	return next >= ClimbClips.end_time(_clip)


func _has_clips(ids: Array[StringName]) -> bool:
	return ids.all(func(id: StringName) -> bool: return _source(id) != null)


func _source(id: StringName) -> ActionClip:
	return character.definition.find_action(id)


## Returns the pixels in a hundredth of the character's leg length.
func _unit() -> float:
	return character.get_leg_length() * absf(character.global_scale.x) / 100.0


func _to_world(place: Vector2) -> Vector2:
	return Vector2(place.x * side, place.y) * _unit()


func _is_steering_away() -> bool:
	return _body.get_move_direction() * side < 0.0


func _held(action: StringName) -> bool:
	return input_enabled and InputMap.has_action(action) and Input.is_action_pressed(action)


func _just_pressed(action: StringName) -> bool:
	return input_enabled and InputMap.has_action(action) and Input.is_action_just_pressed(action)
