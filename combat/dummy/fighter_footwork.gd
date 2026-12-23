class_name FighterFootwork
extends RefCounted
## Gets a fighter that nobody plays around the level: along floors, up ladders and walls, over
## gaps, and over or past an opponent. It holds the buttons of a [VirtualPad] that a player would.
##
## [FighterBrain] decides where to go. Once off the ground, or in a move, it sees that through:
## [method is_busy] is true until then.

enum Move { NONE, TRAVEL, LEAP_OVER, ROLL, HOP_BACK, SLIDE_OFF }

## Close enough to where it wants to be, in pixels.
const ARRIVED: float = 7.0
## How far ahead of itself it looks to stop in time, in seconds.
const FORESIGHT: float = 0.06
## It runs to places further away than this, in pixels.
const RUN_FROM: float = 60.0
## How long it holds down to drop, in seconds. Longer than the controller waits.
const DROP_HOLD: float = 0.22
## A way that takes this much longer than it should is given up, and not tried again for a while.
const PATIENCE: float = 2.5
const AVOID_TIME: float = 6.0
## How far past the opponent it wants to land, in pixels.
const PAST: float = 46.0
## The part of the way of a jump in which it can come down on a platform.
const COMES_DOWN: Vector2 = Vector2(0.4, 1.0)
const LONGEST_MOVE: float = 1.6
## How near to the end of a floor it leaps from if a step is in the way, in pixels.
const STEP_ROOM: float = 20.0
## Distance to the middle of someone from which it falls past them, in pixels.
const CLEAR_OF: float = 25.0
## With its feet this far above theirs, it is on top of someone.
const SHOULDERS: float = 60.0

## Way it steers, and what it holds. [Dummy] turns to where it goes while it travels.
var side: float = 0.0
var move: Move = Move.NONE
var level: LevelMap
## How likely it is to take a way that is a bit longer.
var whim: float = 0.5

var _body: FighterController
var _pad: VirtualPad
var _route: Array[LevelMap.Link] = []
var _goal: LevelMap.Floor
var _is_under_way: bool = false
var _time: float = 0.0
var _avoided: Array[LevelMap.Link] = []
var _avoid_left: float = 0.0
## Where a move wants to land.
var _landing: float = 0.0
var _has_left: bool = false
## Whoever it jumps over or slides off, and does not collide with until it is clear of them.
var _passed: CharacterBody2D


func _init(body: FighterController, pad: VirtualPad) -> void:
	_body = body
	_pad = pad


## Returns whether it has to see something through before anything else.
func is_busy() -> bool:
	return _is_under_way or not move in [Move.NONE, Move.TRAVEL]


func stop() -> void:
	move = Move.NONE
	side = 0.0
	_is_under_way = false
	_route.clear()
	_goal = null


## Returns the floor it stands on, or null in the air.
func get_floor() -> LevelMap.Floor:
	_read_level()
	return level.floor_at(_body.global_position) if _body.is_on_floor() else null


## Returns the floor that someone at [param place] stands on or is above.
func find_floor(place: Vector2) -> LevelMap.Floor:
	_read_level()
	var floor: LevelMap.Floor = level.floor_at(place)
	return floor if floor != null else level.floor_below(place)


## Walks to [param x] on the floor it is on, or stands still when it is there.
func walk_to(x: float, may_run: bool) -> void:
	var here: float = _body.global_position.x + _body.velocity.x * FORESIGHT
	var away: float = x - here
	if absf(away) <= ARRIVED:
		side = 0.0
		return
	_steer(signf(away), may_run and absf(away) > RUN_FROM)


## Goes on its way to [param x] on [param goal], a floor it is not on. Returns false if there is
## no way.
func travel(goal: LevelMap.Floor, x: float, may_run: bool) -> bool:
	var here: LevelMap.Floor = get_floor()
	if here == null or goal == null:
		return false
	if _route.is_empty() or _goal != goal or _route[0].from != here:
		_goal = goal
		_time = 0.0
		_route = level.find_route(here, _body.global_position.x, goal, x, whim, _avoided)
	if _route.is_empty():
		return false
	move = Move.TRAVEL
	var link: LevelMap.Link = _route[0]
	var start: float = clampf(_body.global_position.x, link.start.x, link.start.y)
	if link.way in [LevelMap.Way.LEAP, LevelMap.Way.FALL]:
		_run_off(link, may_run)
		return true
	var is_there: bool = absf(_body.global_position.x - start) <= ARRIVED
	if is_there and absf(_body.velocity.x) < 40.0 or is_there and link.way == LevelMap.Way.JUMP:
		_begin(Move.TRAVEL)
	else:
		walk_to(start, may_run)
	return true


## Jumps over [param who], seen at [param x] nearby, to land behind them.
func leap_over(who: CharacterBody2D, x: float) -> bool:
	if not _begin_toward(Move.LEAP_OVER, x, PAST):
		return false
	_pass_by(who)
	return true


## Rolls past an opponent at [param x], or away from them if [param away] is true.
func roll(x: float, away: bool) -> bool:
	var clip: ActionClip = _find_roll()
	if clip == null or not _body.can_start(clip):
		return false
	var way: float = signf(x - _body.global_position.x) * (-1.0 if away else 1.0)
	if not is_safe(_body.global_position.x + way * get_roll_length()):
		return false
	_landing = _body.global_position.x + way * get_roll_length()
	side = way
	_begin(Move.ROLL)
	_body.character.play_action(clip, way)
	return true


## Jumps away from an opponent at [param x].
func hop_back(x: float) -> bool:
	return _begin_toward(Move.HOP_BACK, 2.0 * _body.global_position.x - x, 0.0)


## Returns whether there is ground at [param x], on the floor that it is on.
func is_safe(x: float) -> bool:
	var floor: LevelMap.Floor = get_floor()
	return floor != null and x > floor.left + 6.0 and x < floor.right - 6.0


## Returns whether a jump from [param from] to [param to] would end on a platform above.
func _is_under_platform(from: float, to: float) -> bool:
	var feet: float = _body.global_position.y
	# Only while it comes down from the top of the jump can a platform catch it.
	var top: float = lerpf(from, to, COMES_DOWN.x)
	var low: float = lerpf(from, to, COMES_DOWN.y)
	var own: LevelMap.Floor = get_floor()
	for floor: LevelMap.Floor in level.floors:
		if floor == own:
			# It can go up, but there is nothing to land on above it.
			continue
		var up: float = feet - floor.height_at(floor.nearest_x((top + low) * 0.5))
		var room: float = LevelMap.EDGE_ROOM
		var is_beside: bool = (
			floor.right + room < minf(top, low) or floor.left - room > maxf(top, low)
		)
		if up > 8.0 and up < _body.movement.jump_height + 4.0 and not is_beside:
			return true
	return false


func get_roll_length() -> float:
	var clip: ActionClip = _find_roll()
	if clip == null or clip.keys.is_empty():
		return 0.0
	var character: ProceduralCharacter2D = _body.character
	var unit: float = character.get_leg_length() * absf(character.global_scale.x) / 100.0
	return clip.keys[-1].travel.x * unit


## Goes on with what it is in the middle of.
func step(delta: float) -> void:
	_time += delta
	_avoid_left -= delta
	if _avoid_left <= 0.0:
		_avoided.clear()
	_check_passing()
	_squeeze_past()
	if _slide_off():
		return
	if not is_busy():
		if _is_climbing():
			# Something broke off its way, so nothing would ever take it down from there.
			_body.climbing.let_go()
		if move == Move.TRAVEL and _time > PATIENCE + 4.0:
			_give_up()
		return
	match move:
		Move.TRAVEL:
			_follow_link()
		Move.ROLL:
			if _time > 0.1 and not _is_rolling() or _time > LONGEST_MOVE:
				stop()
		_:
			_fly()


func _begin(new_move: Move) -> void:
	move = new_move
	_is_under_way = true
	_has_left = false
	_time = 0.0


func _begin_toward(new_move: Move, x: float, past: float) -> bool:
	var here: float = _body.global_position.x
	var way: float = signf(x - here)
	if way == 0.0 or not _body.is_on_floor() or not is_safe(x + way * past):
		return false
	if _is_under_platform(here, x + way * past):
		return false
	_landing = x + way * past
	side = way
	_begin(new_move)
	return true


## A jump in one go: up with the button held, steering to where it wants to land.
func _fly() -> void:
	_pad.press(_body.jump_action)
	_has_left = _has_left or not _body.is_on_floor()
	if _has_left and _body.is_on_floor() or _time > LONGEST_MOVE:
		stop()
		return
	_steer_in_air(_landing)


## Runs over the end of a floor, and jumps there if the way is a leap.
func _run_off(link: LevelMap.Link, may_run: bool) -> void:
	var here: float = _body.global_position.x
	var brink: float = (link.start.x + link.start.y) * 0.5
	var is_leap: bool = link.way == LevelMap.Way.LEAP
	_steer(link.side, may_run or is_leap)
	# Against a step it can't get any nearer than its own width.
	var is_against_step: bool = is_leap and _body.is_on_wall() and absf(here - brink) < STEP_ROOM
	if is_against_step or (here + _body.velocity.x * FORESIGHT * 0.5 - brink) * link.side >= -4.0:
		_begin(Move.TRAVEL)


func _follow_link() -> void:
	if _route.is_empty():
		stop()
		return
	var link: LevelMap.Link = _route[0]
	var is_climbing: bool = _is_climbing()
	var is_grounded: bool = _body.is_on_floor() and not is_climbing
	_has_left = _has_left or not is_grounded
	if is_grounded and _has_left:
		_arrive()
		return
	if _time > link.time + PATIENCE:
		_give_up()
		return
	side = 0.0
	var feet: Vector2 = _body.global_position
	var end: float = link.end
	match link.way:
		LevelMap.Way.JUMP:
			_pad.press(_body.jump_action)
			_steer_in_air(link.to.nearest_x(feet.x))
		LevelMap.Way.LEAP:
			_pad.press(_body.jump_action)
			_steer_in_air(end)
		LevelMap.Way.FALL:
			if is_grounded:
				_steer(link.side, false)
			else:
				_steer_in_air(end)
		LevelMap.Way.GRAB:
			_pad.press(_body.jump_action)
			if _body.velocity.y > -160.0 and not _body.is_on_floor() or is_climbing:
				_climb_up(link.side)
		LevelMap.Way.LADDER:
			_climb_up(0.0)
		LevelMap.Way.WALL:
			_climb_up(link.side)
		LevelMap.Way.DROP:
			# Near the top of a ladder it gets onto that instead, and climbs down.
			if _time < DROP_HOLD or is_climbing:
				_pad.press(_body.move_down_action)


func _climb_up(toward: float) -> void:
	_pad.press(_body.climbing.up_action)
	if toward != 0.0:
		_steer(toward, false)


## It is on the ground again, where it wanted to be or somewhere else.
func _arrive() -> void:
	_is_under_way = false
	_time = 0.0
	var link: LevelMap.Link = _route.pop_front()
	if get_floor() != link.to:
		_route.clear()
	if _route.is_empty():
		move = Move.NONE
		_goal = null


func _give_up() -> void:
	if not _route.is_empty():
		_avoided.append(_route[0])
		_avoid_left = AVOID_TIME
	stop()


func _steer_in_air(x: float) -> void:
	var here: float = _body.global_position.x + _body.velocity.x * FORESIGHT
	side = 0.0
	if absf(x - here) > ARRIVED:
		_steer(signf(x - here), absf(x - here) > 24.0)


func _steer(way: float, runs: bool) -> void:
	side = way
	if way == 0.0:
		return
	_pad.press(_body.move_right_action if way > 0.0 else _body.move_left_action, absf(way))
	if runs:
		_pad.press(_body.run_action)


## Gets down from the head or the shoulders of someone it came down on. Returns whether it does.
func _slide_off() -> bool:
	if _is_climbing():
		return false
	if move != Move.SLIDE_OFF:
		var who: CharacterBody2D = _find_body_under()
		if who == null or who == _passed:
			return false
		# They are in the way there, so it comes from somewhere else.
		_give_up()
		move = Move.SLIDE_OFF
		_time = 0.0
		_landing = 1.0 if _body.global_position.x >= who.global_position.x else -1.0
		_pass_by(who)
	var is_down: bool = _body.is_on_floor() and _time > 0.1
	if _passed == null or is_down or _time > LONGEST_MOVE:
		stop()
		return false
	_steer(_landing, true)
	return true


## On its way to another level, lets it past whoever stands above or below it. Their feet or their
## head would hold it back under a platform that is lower than it is tall.
func _squeeze_past() -> void:
	if move != Move.TRAVEL or _passed != null:
		return
	for index: int in _body.get_slide_collision_count():
		var who: CharacterBody2D = _body.get_slide_collision(index).get_collider() as CharacterBody2D
		if who != null and absf(who.global_position.y - _body.global_position.y) > SHOULDERS:
			_pass_by(who)
			return


## Lets it past [param who] until it is clear of them. Between them and the end of a platform it
## would get stuck.
func _pass_by(who: CharacterBody2D) -> void:
	_stop_passing()
	_passed = who
	_body.add_collision_exception_with(who)


func _stop_passing() -> void:
	if is_instance_valid(_passed):
		_body.remove_collision_exception_with(_passed)
	_passed = null


func _check_passing() -> void:
	if _passed == null or move == Move.LEAP_OVER:
		return
	if not is_instance_valid(_passed):
		_passed = null
	elif absf(_body.global_position.x - _passed.global_position.x) > CLEAR_OF:
		_stop_passing()


## Returns whoever it stands on or leans on from above, or null.
func _find_body_under() -> CharacterBody2D:
	for index: int in _body.get_slide_collision_count():
		var touched: KinematicCollision2D = _body.get_slide_collision(index)
		var who: CharacterBody2D = touched.get_collider() as CharacterBody2D
		if who != null and touched.get_normal().y < -0.1:
			if who.global_position.y - _body.global_position.y > SHOULDERS:
				return who
	return null


func _is_climbing() -> bool:
	return _body.climbing != null and _body.climbing.is_climbing()


func _is_rolling() -> bool:
	var clip: ActionClip = _body.character.get_action()
	return clip != null and clip.id == FighterController.ROLL_CLIP


func _find_roll() -> ActionClip:
	var character: FighterCharacter = _body.character as FighterCharacter
	if character == null or character.definition == null:
		return null
	if character.definition.find_action(FighterController.ROLL_CLIP) == null:
		return null
	var own: ActionClip = character.definition.find_own_action(FighterController.ROLL_CLIP)
	return own if own != null or character.ground_roll == null else character.ground_roll


func _read_level() -> void:
	if level == null:
		var layers: int = _body.climbing.climb_layers if _body.climbing != null else 0
		level = LevelMap.new(_body, _body.movement, layers)
