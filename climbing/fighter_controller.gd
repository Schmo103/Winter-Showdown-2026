class_name FighterController
extends PlatformerController2D
## The addon's platformer controller with what this game adds: sprinting backward at full speed,
## dropping through one-way platforms with down, a slide that keeps its speed, and room for
## [ClimbControls] to move the body.

## How long a platform lets the body through, in seconds.
const DROP_TIME: float = 0.25
## Size of the space under the feet that is searched for platforms.
const FOOTPRINT: Vector2 = Vector2(22.0, 6.0)
const SLIDE_CLIP: StringName = &"slide"
## The moment of the slide clip when the body is all the way down.
const SLIDE_DOWN: float = 0.42
## Slower than this, in pixels per second, nothing is left of a slide.
const SLIDE_OVER: float = 20.0

## Does the climbing, if there is any. [ClimbControls] fills it in.
var climbing: ClimbControls

var _is_moving: bool = false
var _forced_side: float = 0.0
var _forced_left: float = 0.0
## The platforms the body drops through now.
var _dropped: Array[PhysicsBody2D] = []
var _drop_left: float = 0.0
## Speed before this frame.
var _speed_before: float = 0.0
## Speed of the slide, or 0 while there is none.
var _slide_speed: float = 0.0
var _was_sliding: bool = false


func _ready() -> void:
	# The addon also jumps with W and up, which climb here.
	InputDefaults.add(jump_action, [InputDefaults.key(KEY_SPACE), InputDefaults.pad(JOY_BUTTON_A)])
	super()


func _physics_process(delta: float) -> void:
	_forced_left -= delta
	_drop_left -= delta
	if _drop_left <= 0.0:
		_stop_dropping()
	if _just_pressed(move_down_action) and _can_drop():
		_drop()
	_speed_before = velocity.x
	_was_sliding = _was_sliding and _is_sliding()
	_leave_slide()
	# The addon asks this to keep a body that backs away from running.
	_is_moving = true
	super(delta)
	_is_moving = false
	if movement is FighterMovement:
		(movement as FighterMovement).is_coasting = false


func is_backing_away() -> bool:
	return not _is_moving and super()


## Steers to [param side] for [param seconds], whatever the player does. A jump off a wall gets
## away from it this way while the player still steers into it.
func force_direction(side: float, seconds: float) -> void:
	_forced_side = side
	_forced_left = seconds


## Lets a jump break off a slide, and lets the body coast on after one.
func _leave_slide() -> void:
	var rules: FighterMovement = movement as FighterMovement
	if rules == null or _slide_speed == 0.0:
		return
	var is_sliding: bool = _is_sliding()
	if is_sliding and is_on_floor() and _just_pressed(jump_action):
		character.stop_action()
		is_sliding = false
	if is_sliding:
		return
	if not is_on_floor() or absf(velocity.x) < SLIDE_OVER or velocity.x * _slide_speed < 0.0:
		_slide_speed = 0.0
		return
	rules.is_coasting = true


func _is_sliding() -> bool:
	if character == null or not character.is_action_moving_body():
		return false
	return character.get_action().id == SLIDE_CLIP


func _move_with_clip(delta: float, on_floor: bool) -> void:
	super(delta, on_floor)
	var rules: FighterMovement = movement as FighterMovement
	if rules == null or not _is_sliding():
		return
	var planned: float = velocity.x
	if not _was_sliding:
		_was_sliding = true
		_slide_speed = maxf(absf(_speed_before) * rules.slide_boost, absf(planned))
		_slide_speed *= signf(planned if planned != 0.0 else _speed_before)
	elif is_on_wall():
		_slide_speed = 0.0
	_slide_speed = move_toward(_slide_speed, 0.0, rules.slide_friction * delta)
	velocity.x = _slide_speed
	var is_down: bool = character.get_action_time() >= SLIDE_DOWN
	if is_down and absf(_slide_speed) > rules.slide_end_speed:
		character.pause_action(delta * 0.5)


func _can_drop() -> bool:
	if not is_on_floor() or (climbing != null and climbing.is_climbing()):
		return false
	return character == null or character.can_act()


## Lets the body fall through the platforms it stands on. Solid ground stays.
func _drop() -> void:
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = FOOTPRINT
	var query: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, global_position)
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	var found: Array[PhysicsBody2D] = []
	for hit: Dictionary in get_world_2d().direct_space_state.intersect_shape(query):
		var platform: PhysicsBody2D = hit["collider"] as PhysicsBody2D
		if platform is CharacterBody2D:
			continue
		if platform == null or not ClimbFinder.is_one_way(hit):
			return
		found.append(platform)
	_stop_dropping()
	_dropped = found
	_drop_left = DROP_TIME
	for platform: PhysicsBody2D in _dropped:
		add_collision_exception_with(platform)


func _stop_dropping() -> void:
	for platform: PhysicsBody2D in _dropped:
		if is_instance_valid(platform):
			remove_collision_exception_with(platform)
	_dropped.clear()


func _axis() -> float:
	return _forced_side if _forced_left > 0.0 else super()


func _climb(delta: float) -> void:
	if climbing == null or not climbing.is_climbing():
		super(delta)
		return
	velocity = climbing.plan_velocity(delta)
	move_and_slide()
	_was_on_floor = is_on_floor()
