class_name ClimbControls
extends Node
## Lets a [FighterController] climb ladders, walls and ledges with the character's own climbing
## animations.
##
## Put it beside the character, under the body. While climbing, the animation says where the body
## goes and nothing is in its way.
##
## Hold up to climb: at a ladder, a wall, or a ledge while in the air. Without up, the
## body goes past them. A tap of up at a ledge hangs from it. Let go of up to hold still on a ladder
## and to slide down a wall. Down climbs down, also from the top of a ladder. Jump jumps off.

enum State { NONE, LADDER, WALL, SLIDE, HANG, PULL_UP, KICK_OFF }

const LADDER_UP: StringName = &"ladder_up"
const LADDER_DOWN: StringName = &"ladder_down"
const WALL_CLIMB: StringName = &"wall_climb"
const WALL_SLIDE: StringName = &"wall_slide"
const LEDGE_CLIMB: StringName = &"ledge_climb"
## How far the feet may be above or below the end of a ladder to use it.
const LADDER_SLACK: float = 4.0
## The lowest and highest ledge to pull up onto, in hundredths of a leg length above the feet.
const LEDGE_HEIGHTS: Vector2 = Vector2(45.0, 280.0)
## Pixels between two rungs. A ladder that is no multiple of it gets slightly closer or wider ones.
const LADDER_RUNG_GAP: float = 16.0
## How far up a wall without an edge is climbed at most in one go, in pixels.
const WALL_LOOKAHEAD: float = 800.0
## A wall is at least this high, in hundredths of a leg length.
const WALL_HEIGHT: float = 150.0
## Fastest speed that is carried into a climb, in pixels per second.
const FASTEST_ENTRY: float = 220.0
## Speed at which the body is pulled to what it grabs from further away, in pixels per second.
const SNAP_SPEED: float = 380.0
## Time to take on the first pose, coming from anywhere and from another part of the climb.
const GRAB_TIME: float = 0.1
## Up let go within this time after grabbing a ledge hangs from it.
const TAP_TIME: float = 0.2
const LINK_TIME: float = 0.07
## Time to go back to standing or falling after a climb.
const FADE_TIME: float = 0.14

@export var character: ProceduralCharacter2D
## When false, buttons are ignored, as if none were pressed.
@export var input_enabled: bool = true
## How far away a ladder, wall or edge can be grabbed, in pixels from the middle of the body.
@export var reach: float = 26.0
## The same for a wall, whether its edge is ahead of the body or already behind it.
@export var wall_reach: float = 60.0
## The same for a ledge.
@export var ledge_reach: float = 38.0
## How far the edge of a platform can be behind the middle of the body.
@export var ledge_slack: float = 8.0
## The same for getting down onto a ladder from its top.
@export var top_reach: float = 40.0
## Layers with walls that can be climbed, but that the body walks past.
@export_flags_2d_physics var climb_layers: int = 2
## Time after letting go before anything can be grabbed again.
@export_range(0.0, 1.0, 0.01, "suffix:s") var regrab_time: float = 0.2
## How long a jump off a wall gets away from it before the player steers again.
@export_range(0.0, 1.0, 0.01, "suffix:s") var kick_time: float = 0.16

@export_group("Grabbing hold")
## Whoever is busy with one of these grabs nothing: the hands are full in a fight.
@export var busy_actions: Array[StringName] = [
	ControlLayout.THRUST, ControlLayout.OVERHEAD, ControlLayout.UNDERHAND, ControlLayout.KICK,
	ControlLayout.GUARD, ControlLayout.THROW, ControlLayout.DASH, ControlLayout.ROLL, ControlLayout.CROUCH,
]
## How long they stay busy after that, or after they were hit or did anything else.
@export_range(0.0, 2.0, 0.01, "suffix:s") var busy_time: float = 0.25
## How long up has to be held to get on a ladder or wall, standing still, and while walking or facing an
## opponent.
@export_range(0.0, 1.0, 0.01, "suffix:s") var up_time: float = 0.1
@export_range(0.0, 1.0, 0.01, "suffix:s") var moving_up_time: float = 0.28

@export_group("Speed")
## How much faster than drawn the climbing plays on ladders and walls.
@export_range(0.5, 6.0, 0.05) var climb_rate: float = 3.0
## The same for getting over an edge.
@export_range(0.5, 6.0, 0.05) var pull_rate: float = 2.2
## The same for sliding down a wall.
@export_range(0.5, 6.0, 0.05) var slide_rate: float = 2.0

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
## Rung the feet were at when the move started, counted from the bottom.
var rung: int = 0
## 1 while the ladder move goes up, -1 while it goes down.
var way: int = 1
## The edge at the top of a wall or ladder, or INF if there is nothing to get onto.
var edge: Vector2 = Vector2.INF
## The face of the wall.
var face: float = 0.0
## Where the body was when the move started.
var start: Vector2 = Vector2.ZERO

var _move: ClimbMove
var _finder: ClimbFinder
var _mask: int = 0
var _is_paused: bool = false
var _regrab_left: float = 0.0
## True from a climb until up is let go, so that one press does not start the next climb.
var _is_up_used: bool = false
## True from grabbing a ledge until it is clear whether the body hangs there or gets over it.
var _can_hang: bool = false
## Seconds that they are still busy with something else, and since when up is held without that.
var _busy_for: float = 0.0
var _up_for: float = 0.0
## The way the player steered into the climb, until they steer differently. A wall can be on the
## other side.
var _entry_steering: float = 0.0

@onready var _body: FighterController = get_parent() as FighterController


func _ready() -> void:
	# Decides before the controller moves the body.
	process_physics_priority = -5
	if character == null:
		character = ProceduralCharacter2D.find_near(self)
	if _body == null or character == null:
		push_warning("%s: needs a FighterController with a character." % name)
		set_physics_process(false)
		return
	_body.climbing = self
	_mask = _body.collision_mask
	_finder = ClimbFinder.new(_body, climb_layers)
	character.rebuilt.connect(let_go)


func _physics_process(delta: float) -> void:
	_regrab_left -= delta
	_is_up_used = _is_up_used and _held(up_action)
	if signf(_body.get_move_direction()) != _entry_steering:
		_entry_steering = 0.0
	_watch_hands(delta)
	if state == State.NONE:
		if _busy_for < busy_time and character.can_act() and character.definition != null:
			_look_for_hold()
	elif character.get_action() != _move.clip or not character.is_action_moving_body():
		_on_move_over()
	else:
		_is_paused = false
		_climb(delta)


## Returns whether the body works its way up right now.
func is_climbing_up() -> bool:
	match state:
		State.WALL, State.PULL_UP:
			return true
		State.LADDER:
			return way > 0 and not _is_paused
	return false


## Returns whether the body is on a ladder, wall or ledge.
func is_climbing() -> bool:
	return state != State.NONE


## Returns whether both hands and feet took hold between [param from] and [param to], two times of the clip.
func passes_rest(from: float, to: float) -> bool:
	if _move == null:
		return false
	for rest: float in _move.rests:
		if from < rest and to >= rest:
			return true
	return false


## Gets down onto a ladder from its top, if there is one. [FighterController] calls it.
func climb_down() -> bool:
	if is_climbing() or not input_enabled or character.definition == null or _busy_for > 0.0:
		return false
	return _grab_ladder(-1)


## Returns the speed that takes the body to where the climb has it after [param delta] seconds.
func plan_velocity(delta: float) -> Vector2:
	if _is_paused:
		return Vector2.ZERO
	var time: float = character.get_action_time() + delta * _move.clip.speed
	if state == State.HANG and time > _move.clip.loop_to:
		time -= _move.clip.loop_to - _move.clip.loop_from
	return (start + _to_world(_move.place_at(time)) - _body.global_position) / delta


## Lets go of whatever is being climbed and goes on at [param speed].
func let_go(speed: Vector2 = Vector2.ZERO) -> void:
	if state == State.NONE:
		return
	if character.get_action() == _move.clip:
		character.stop_action()
	_end()
	_body.velocity = speed


## Counts how long up is held by someone who does nothing else.
func _watch_hands(delta: float) -> void:
	var is_busy: bool = not is_climbing() and (
		character.get_action() != null or not character.can_act() or busy_actions.any(_held)
	)
	_busy_for = busy_time if is_busy else _busy_for - delta
	_up_for = _up_for + delta if _held(up_action) and _busy_for <= 0.0 else 0.0


## Returns whether up is meant for climbing: it is held for long enough, and further than to the side.
func _wants_up() -> bool:
	var sideways: float = absf(_body.get_move_direction())
	var is_occupied: bool = sideways > 0.0 or _body.faces_opponent
	return _up_for >= (moving_up_time if is_occupied else up_time) and _body.pad.get_strength(up_action) >= sideways


func _look_for_hold() -> void:
	var on_floor: bool = _body.is_on_floor()
	if not _held(up_action) or _is_up_used or _regrab_left > 0.0:
		return
	var wants_up: bool = _wants_up()
	if on_floor and not wants_up or wants_up and _grab_ladder(1):
		return
	var steering: float = signf(_body.get_move_direction())
	if steering == 0.0:
		var toward: float = _side_of_nearest_wall()
		if not _grab_ledge(toward, on_floor) and wants_up:
			_grab_wall(toward, wall_reach)
	elif not _grab_ledge(steering, on_floor) and wants_up and not _grab_wall(steering, wall_reach):
		# On the way out from in front of a tower, its other edge is the one that comes next.
		_grab_wall(-steering, 0.0)
	if is_climbing():
		_entry_steering = steering


func _climb(delta: float) -> void:
	var time: float = character.get_action_time()
	if state == State.KICK_OFF:
		return
	_move.clip.speed = _body.get_climb_rate() if is_climbing_up() else 1.0
	if state == State.PULL_UP or time > _pull_time():
		_get_over(time)
		return
	if _just_pressed(leave_action):
		_jump_off()
		return
	match state:
		State.LADDER:
			_climb_ladder(time, delta)
		State.WALL:
			_climb_wall()
		State.SLIDE:
			_slide_down()
		State.HANG:
			_hang()


#region Ladders
## Gets on a ladder to go up for 1, or down over its top for -1.
func _grab_ladder(new_way: int) -> bool:
	var found: Rect2 = _finder.find_ladder(reach if new_way > 0 else top_reach, LADDER_SLACK)
	var feet: Vector2 = _body.global_position
	var is_on_top: bool = feet.y <= found.position.y + LADDER_SLACK * 2.0
	if not found.has_area() or is_on_top != (new_way < 0):
		return false
	if not _has_clips([LADDER_UP, LADDER_DOWN, LEDGE_CLIMB]):
		return false
	ladder = found
	var ahead: float = signf(found.get_center().x - feet.x) * new_way
	side = _side_of_ladder(ahead if ahead != 0.0 else float(character.get_facing()))
	edge = _ladder_edge()
	if new_way < 0:
		rung = _top_rung()
	else:
		# The next rung up, so that the body is on its way at once.
		var height: float = (ladder.end.y - feet.y) / _rung_gap()
		rung = clampi(ceili(height + 0.25), 0, _top_rung())
	var lead: float = GRAB_TIME
	if new_way < 0:
		# From further away it takes a step first.
		lead = maxf(lead, absf(_stand_on(edge).x - feet.x) / FASTEST_ENTRY)
	_step_on_ladder(new_way, new_way < 0, lead)
	return true


## Climbs on from the rung the feet are at, up for 1 and down for -1. With [param from_top], it
## gets down over the edge first.
func _step_on_ladder(new_way: int, from_top: bool, lead: float) -> void:
	way = new_way
	var source: ActionClip = _source(LADDER_UP if way > 0 else LADDER_DOWN)
	var move: ClimbMove = _start_move(source)
	if from_top:
		ClimbClips.add_climb_over(move, _source(LEDGE_CLIMB), _to_clip(edge), pull_rate, lead)
		lead = LINK_TIME
	var count: int = _top_rung() - rung if way > 0 else rung
	var stretch: float = _rung_gap() / _unit() / ClimbClips.RUNG
	var place: Vector2 = _to_clip(_rung_place(rung))
	ClimbClips.add_steps(move, source, place, count, rung % 2 == 0, stretch, climb_rate, lead)
	if way > 0 and _can_get_off():
		lead = LINK_TIME if count > 0 else lead
		ClimbClips.add_pull_up(move, _source(LEDGE_CLIMB), _to_clip(edge), pull_rate, lead)
	elif move.clip.keys.is_empty():
		let_go()
		return
	_play(State.LADDER if count > 0 else State.PULL_UP, move)


func _climb_ladder(time: float, delta: float) -> void:
	var wanted: int = int(_held(up_action)) - int(_held(down_action))
	# Only between two steps are both hands and feet on a rung.
	var passed: int = -1
	for index: int in _move.rests.size():
		var rest: float = _move.rests[index]
		if time <= rest and time + delta > rest:
			passed = index
	if passed < 0:
		return
	var is_last: bool = passed == _move.rests.size() - 1
	if is_last and way < 0 and wanted <= 0:
		let_go()
	elif wanted == -way:
		rung += way * passed
		_step_on_ladder(wanted, false, LINK_TIME)
	elif wanted == 0 or (is_last and is_inf(_move.free_from)):
		_is_paused = true
		character.pause_action(delta * 1.5)


func _can_get_off() -> bool:
	return _finder.has_floor(_stand_on(edge)) and _finder.has_room(_stand_on(edge))


## Returns the side to climb a ladder toward: the one with a floor at the top, and
## [param wanted] if both or none have.
func _side_of_ladder(wanted: float) -> float:
	for choice: float in [wanted, -wanted]:
		side = choice
		edge = _ladder_edge()
		if _can_get_off():
			return choice
	return wanted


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
## Returns the side of the nearest wall in reach, or the side the character faces.
func _side_of_nearest_wall() -> float:
	var nearest: float = INF
	var best: float = float(character.get_facing())
	for toward: float in [best, -best]:
		var found: float = _finder.find_wall(toward, wall_reach, WALL_HEIGHT * _unit(), wall_reach)
		var away: float = absf(found - _body.global_position.x)
		if not is_nan(found) and away < nearest:
			nearest = away
			best = toward
	return best


## Climbs the wall whose face is up to [param ahead] in front of the body, or behind it.
func _grab_wall(steering: float, ahead: float) -> bool:
	if not _has_clips([WALL_CLIMB, WALL_SLIDE, LEDGE_CLIMB]):
		return false
	var found: float = _finder.find_wall(steering, ahead, WALL_HEIGHT * _unit(), wall_reach)
	if is_nan(found):
		return false
	side = steering
	face = found
	var top: float = _finder.find_wall_top(face, side)
	edge = Vector2(face, _body.global_position.y - top) if top > 0.0 else Vector2.INF
	if edge != Vector2.INF and not _finder.has_room(_stand_on(edge)):
		edge = Vector2.INF
	return _climb_up_wall(_time_to(face - side * ClimbClips.FACE_AHEAD * _unit()))


func _climb_up_wall(lead: float) -> bool:
	var source: ActionClip = _source(WALL_CLIMB)
	var step: float = ClimbClips.step_height(source)
	var feet: float = _body.global_position.y
	# Without an edge to reach, it goes on as far as the head has room.
	var count: int = floori(_finder.room_above(WALL_LOOKAHEAD) / _unit() / step)
	var stretch: float = 1.0
	if edge != Vector2.INF:
		var height: float = (feet - edge.y) / _unit() - ClimbClips.HAND_HEIGHT
		count = maxi(roundi(height / step), 0)
		stretch = height / (count * step) if count > 0 else 1.0
	if count == 0 and edge == Vector2.INF:
		return false
	var move: ClimbMove = _start_move(source)
	var place: Vector2 = Vector2(face - side * ClimbClips.FACE_AHEAD * _unit(), feet)
	ClimbClips.add_steps(move, source, _to_clip(place), count, true, stretch, climb_rate, lead)
	if edge != Vector2.INF:
		lead = LINK_TIME if count > 0 else lead
		ClimbClips.add_pull_up(move, _source(LEDGE_CLIMB), _to_clip(edge), pull_rate, lead)
	_play(State.WALL if count > 0 else State.PULL_UP, move)
	return true


func _climb_wall() -> void:
	if _is_steering_away():
		let_go()
	elif not _held(up_action) or _has_arrived():
		_start_slide(LINK_TIME)


func _start_slide(lead: float) -> bool:
	var source: ActionClip = _source(WALL_SLIDE)
	var feet: float = _body.global_position.y
	var floor_depth: float = _finder.floor_below(ClimbFinder.TALLEST_WALL)
	var distance: float = _finder.wall_below(face, side, floor_depth)
	if distance < LADDER_SLACK:
		let_go()
		return false
	var move: ClimbMove = _start_move(source)
	var place: Vector2 = Vector2(face - side * ClimbClips.slide_ahead(source) * _unit(), feet)
	ClimbClips.add_slide(move, source, _to_clip(place), distance / _unit(), slide_rate, lead)
	_play(State.SLIDE, move)
	return true


func _slide_down() -> void:
	if _is_steering_away() or _has_arrived():
		let_go()
	elif _held(up_action) and not _is_up_used:
		_climb_up_wall(LINK_TIME)


func _grab_ledge(steering: float, on_floor: bool) -> bool:
	if not _has_clips([LEDGE_CLIMB]):
		return false
	var heights: Vector2 = LEDGE_HEIGHTS * _unit()
	var found: Vector2 = _finder.find_ledge(steering, ledge_reach, heights.x, heights.y)
	if found == Vector2.INF or not _finder.has_room(_stand_on(found, steering)):
		return false
	var height: float = _body.global_position.y - found.y
	# Platforms are for jumping onto. They are only climbed in the air, and not from under them.
	var is_solid: bool = not is_nan(_finder.find_wall(steering, ledge_reach, height - 6.0))
	var is_ahead: bool = (found.x - _body.global_position.x) * steering >= -ledge_slack
	if not is_solid and (on_floor or not is_ahead):
		return false
	side = steering
	edge = found
	_pull_up(_time_to(edge.x - side * ClimbClips.FACE_AHEAD * _unit()))
	# The feet need room below the edge.
	var hang_depth: float = edge.y - ClimbClips.LIP.y * _unit() - _body.global_position.y
	_can_hang = not on_floor and hang_depth < _finder.floor_below(ClimbFinder.TALLEST_WALL)
	return true


func _pull_up(lead: float) -> void:
	var source: ActionClip = _source(LEDGE_CLIMB)
	var move: ClimbMove = _start_move(source)
	ClimbClips.add_pull_up(move, source, _to_clip(edge), pull_rate, lead)
	_play(State.PULL_UP, move)


func _start_hang() -> void:
	var source: ActionClip = _source(LEDGE_CLIMB)
	var move: ClimbMove = _start_move(source)
	ClimbClips.add_hang(move, source, _to_clip(edge), GRAB_TIME)
	_play(State.HANG, move)


func _hang() -> void:
	if _held(down_action) or _is_steering_away():
		let_go()
	elif _held(up_action):
		_pull_up(LINK_TIME)


## Goes on with walking, running or jumping as soon as the feet are over the edge.
func _get_over(time: float) -> void:
	_can_hang = _can_hang and time < TAP_TIME
	if _can_hang and not _held(up_action):
		_can_hang = false
		_start_hang()
		return
	if time < _move.free_from:
		return
	var steering: float = _body.get_move_direction()
	if _just_pressed(leave_action):
		let_go(Vector2(steering * _run_speed(), 0.0))
		_body.jump()
	elif steering != 0.0:
		let_go(Vector2(steering * _run_speed(), 0.0))


func _stand_on(place: Vector2, toward: float = side) -> Vector2:
	var stand: Vector2 = ClimbClips.stand(_source(LEDGE_CLIMB)) * _unit()
	return place + Vector2(stand.x * toward, stand.y)


#endregion


#region Leaving
func _jump_off() -> void:
	if state == State.WALL or state == State.SLIDE:
		var move: ClimbMove = _start_move(_source(WALL_SLIDE))
		ClimbClips.add_kick(move, _source(WALL_SLIDE), pull_rate, LINK_TIME * 0.5)
		_play(State.KICK_OFF, move)
		return
	var steering: float = _body.get_move_direction()
	let_go(Vector2(steering * _body.movement.run_speed, 0.0))
	_body.jump()


## Called once the move has come to its end, or something else took its place.
func _on_move_over() -> void:
	var kicked_off: bool = state == State.KICK_OFF and character.get_action() == _move.clip
	_end()
	_body.velocity = Vector2.ZERO
	if kicked_off:
		# With up still held, steering back into the wall catches it again.
		_is_up_used = false
		_body.velocity.x = -side * _body.movement.run_speed
		_body.force_direction(-side, kick_time)
		_body.jump()


func _end() -> void:
	state = State.NONE
	_can_hang = false
	_move = null
	_is_paused = false
	_regrab_left = regrab_time
	_is_up_used = true
	_body.collision_mask = _mask
	character.ground_probe_override = Callable()


#endregion


## Returns a move that goes on from where the body is and how fast it moves.
func _start_move(source: ActionClip) -> ClimbMove:
	start = _body.global_position
	var speed: Vector2 = _body.velocity.limit_length(FASTEST_ENTRY) / _unit()
	return ClimbMove.new(source, Vector2(speed.x * side, speed.y))


func _play(new_state: State, move: ClimbMove) -> void:
	state = new_state
	_move = move
	# At the end of a pull-up or kick the controller takes over. The others wait there.
	var goes_on: bool = state == State.KICK_OFF or not is_inf(move.free_from)
	move.finish(not goes_on, FADE_TIME)
	# The body passes edges and one-way floors that its box would catch on.
	_body.collision_mask = 0
	character.ground_probe_override = _probe_ground
	character.play_action(move.clip, side)


## Feels for the ground under the legs, as the character does by itself. A floor the feet are
## not over yet is left out, or it would push the legs up as soon as it comes near.
func _probe_ground(from: Vector2, to: Vector2, mask: int) -> Dictionary:
	if is_equal_approx(from.x, to.x):
		from.y = maxf(from.y, _body.global_position.y - LADDER_SLACK)
	var query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(from, to, mask)
	query.exclude = [_body.get_rid()]
	return _body.get_world_2d().direct_space_state.intersect_ray(query)


## Returns when the way up is over and the pull-up starts.
func _pull_time() -> float:
	if is_inf(_move.free_from) or _move.rests.is_empty():
		return INF
	return _move.rests[-1]


## Returns whether the last pose is reached within this frame.
func _has_arrived() -> bool:
	return character.get_action_time() + get_physics_process_delta_time() >= _move.end()


func _run_speed() -> float:
	var running: bool = _held(_body.run_action)
	return _body.movement.run_speed if running else _body.movement.walk_speed


func _has_clips(ids: Array[StringName]) -> bool:
	return ids.all(func(id: StringName) -> bool: return _source(id) != null)


func _source(id: StringName) -> ActionClip:
	return character.definition.find_action(id)


## Returns the pixels in a hundredth of the character's leg length.
func _unit() -> float:
	return character.get_leg_length() * absf(character.global_scale.x) / 100.0


func _to_world(place: Vector2) -> Vector2:
	return Vector2(place.x * side, place.y) * _unit()


## Returns [param place] as it is seen from where the move starts, the way clips measure it.
func _to_clip(place: Vector2) -> Vector2:
	var away: Vector2 = (place - _body.global_position) / _unit()
	return Vector2(away.x * side, away.y)


## Returns how long the body takes to get to [param x] from where it is.
func _time_to(x: float) -> float:
	return maxf(GRAB_TIME, absf(x - _body.global_position.x) / SNAP_SPEED)


func _is_steering_away() -> bool:
	if _entry_steering != 0.0:
		return false
	return _body.get_move_direction() * side < 0.0


func _held(action: StringName) -> bool:
	return input_enabled and _body.pad.is_pressed(action)


func _just_pressed(action: StringName) -> bool:
	return input_enabled and _body.pad.is_just_pressed(action)
