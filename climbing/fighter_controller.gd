class_name FighterController
extends PlatformerController2D
## The addon's platformer controller with what this game adds: sprinting backward at full speed,
## dropping through one-way platforms with down, a slide that keeps its speed, and room for
## [ClimbControls] to move the body.
##
## Jump and down together while running slide. Jump again in the air rolls.

## How long a platform lets the body through, in seconds.
const DROP_TIME: float = 0.25
## Size of the space under the feet that is searched for platforms.
const FOOTPRINT: Vector2 = Vector2(22.0, 6.0)
const SLIDE_CLIP: StringName = &"slide"
const ROLL_CLIP: StringName = &"roll"
const AIR_ROLL_CLIP: StringName = &"air_roll"
const DODGE_CLIPS: Array[StringName] = [ROLL_CLIP, &"dash", &"backstep"]
## Jump and down count as pressed together within this time, in seconds.
const TOGETHER: float = 0.08
## A runner who presses down only drops through a platform after this time, in case jump follows.
const DROP_WAIT: float = 0.05
## The moment of the slide clip when the body is all the way down.
const SLIDE_DOWN: float = 0.42
## Slower than this, in pixels per second, nothing is left of a slide.
const SLIDE_OVER: float = 20.0

## What moves cost. Empty never tires.
@export var stamina_rules: StaminaRules

## What is left of the fighter's stamina, or null without [member stamina_rules].
var stamina: Stamina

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
## Seconds since a running jump started.
var _since_jump: float = INF
## Seconds until down does what it does by itself, or INF while it is not waiting.
var _down_wait: float = INF
## True while the body goes back to the ground to slide, because down came just after jump.
var _is_diving: bool = false
var _air_rolls_left: int = 0
var _was_climbing: bool = false
## True for a frame in which the jump button did something else than jump.
var _is_jump_taken: bool = false


func _ready() -> void:
	# The addon also jumps with W and up, which climb here.
	InputDefaults.add(jump_action, [InputDefaults.key(KEY_SPACE), InputDefaults.pad(JOY_BUTTON_A)])
	if stamina_rules != null:
		stamina = Stamina.new(stamina_rules)
	super()


func _physics_process(delta: float) -> void:
	_forced_left -= delta
	_drop_left -= delta
	if _drop_left <= 0.0:
		_stop_dropping()
	_tire(delta)
	_read_down(delta)
	_read_jump(delta)
	_speed_before = velocity.x
	_was_sliding = _was_sliding and _is_sliding()
	_leave_slide()
	# The addon asks this to keep a body that backs away from running.
	_is_moving = true
	super(delta)
	_is_moving = false
	_is_jump_taken = false
	_was_climbing = _is_climbing()
	if movement is FighterMovement:
		(movement as FighterMovement).is_coasting = false
		(movement as FighterMovement).vigor = 1.0


## A fighter who is out of breath waits with everything that costs stamina.
func can_start(clip: ActionClip) -> bool:
	return super(clip) and _has_breath_for(clip)


## Returns how fast the fighter climbs up, compared to a fresh one.
func get_climb_rate() -> float:
	return lerpf(stamina_rules.tired_climb, 1.0, stamina.vigor) if stamina != null else 1.0


func is_backing_away() -> bool:
	return not _is_moving and super()


## Steers to [param side] for [param seconds], whatever the player does. A jump off a wall gets
## away from it this way while the player still steers into it.
func force_direction(side: float, seconds: float) -> void:
	_forced_side = side
	_forced_left = seconds


func jump() -> void:
	_since_jump = 0.0 if _is_sprinting() else INF
	super()


func _on_action_started(clip: ActionClip) -> void:
	super(clip)
	if stamina != null:
		stamina.pay(stamina_rules.cost_of(clip, character.definition), stamina_rules)


func _has_breath_for(clip: ActionClip) -> bool:
	if stamina == null or not stamina.is_out_of_breath:
		return true
	return (
		not StaminaRules.is_guard(clip) and stamina_rules.cost_of(clip, character.definition) <= 0.0
	)


## Uses and refills stamina, and slows down a fighter who has none.
func _tire(delta: float) -> void:
	if stamina == null:
		return
	var is_guarding: bool = character != null and StaminaRules.is_guard(character.get_action())
	var drain: float = 0.0
	if _is_climbing():
		drain = stamina_rules.climb if climbing.is_climbing_up() else 0.0
	elif is_guarding:
		drain = stamina_rules.guard
	elif _is_sprinting() and not stamina.is_out_of_breath:
		drain = stamina_rules.run
	stamina.step(delta, drain, stamina_rules)
	if is_guarding and stamina.is_out_of_breath:
		character.stop_action()
	if movement is FighterMovement:
		(movement as FighterMovement).vigor = stamina.vigor
		(movement as FighterMovement).tired_walk = stamina_rules.tired_walk


## Down gets onto a ladder from its top, or drops through a platform.
func _read_down(delta: float) -> void:
	_down_wait -= delta
	if _just_pressed(move_down_action):
		_down_wait = DROP_WAIT if _is_sprinting() else 0.0
		if _since_jump <= TOGETHER and not is_on_floor() and velocity.y < 0.0:
			_is_diving = true
	if _down_wait > 0.0:
		return
	_down_wait = INF
	if _can_drop() and not (climbing != null and climbing.climb_down()):
		_drop()


## Jump slides while down is held in a run, and rolls in the air.
func _read_jump(delta: float) -> void:
	_since_jump += delta
	if is_on_floor() or _is_climbing():
		_air_rolls_left = movement.air_rolls if movement is FighterMovement else 0
	if _is_diving:
		if is_on_floor():
			_is_diving = false
			_play(SLIDE_CLIP)
		else:
			velocity.y = movement.fast_fall_max_speed
			_jump_held = false
	if not _just_pressed(jump_action) or _is_climbing() or _was_climbing:
		return
	if is_on_floor():
		_is_jump_taken = (
			_pressed(move_down_action) and _is_sprinting() and _can_act() and _play(SLIDE_CLIP)
		)
	elif _coyote_left <= 0.0 and _air_rolls_left > 0 and _can_act() and not _is_landing():
		_is_jump_taken = _play(ROLL_CLIP)
		_air_rolls_left -= int(_is_jump_taken)
	if _is_jump_taken:
		_down_wait = INF


## Plays the clip called [param id] the way the body goes, if the character has it.
func _play(id: StringName) -> bool:
	var clip: ActionClip = null
	if character != null and character.definition != null:
		clip = character.definition.find_action(id)
	if clip == null or not _has_breath_for(clip):
		return false
	var side: float = _axis()
	character.play_action(clip, side if side != 0.0 else signf(velocity.x))
	return true


func _is_sprinting() -> bool:
	if not is_on_floor() or not _pressed(run_action):
		return false
	return _axis() * velocity.x > 0.0 and absf(velocity.x) > movement.walk_speed


func _is_climbing() -> bool:
	return climbing != null and climbing.is_climbing()


func _can_act() -> bool:
	return character == null or character.can_act()


## Returns whether the ground is so near that a press of jump is meant for the next jump.
func _is_landing() -> bool:
	if velocity.y <= 0.0:
		return false
	return test_move(global_transform, Vector2(0.0, velocity.y * movement.jump_buffer_time))


func _just_pressed(action: StringName) -> bool:
	return not (_is_jump_taken and action == jump_action) and super(action)


## Lets a jump or an edge break off a slide, and lets the body coast on after one.
func _leave_slide() -> void:
	var rules: FighterMovement = movement as FighterMovement
	if rules == null or _slide_speed == 0.0:
		return
	var is_sliding: bool = _is_sliding()
	if is_sliding and (not is_on_floor() or _just_pressed(jump_action)):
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
	if rules == null:
		return
	if not _is_sliding():
		_dodge(rules, delta, on_floor)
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


## Makes a roll, dash or backstep as fast as [param rules] say, or as the body already was.
func _dodge(rules: FighterMovement, delta: float, on_floor: bool) -> void:
	var clip: ActionClip = character.get_action()
	if not on_floor or not clip.id in DODGE_CLIPS:
		return
	var way: float = signf(velocity.x)
	if way == 0.0 and _axis() * _speed_before >= 0.0:
		# The clip is still drawing up for it.
		way = signf(_speed_before)
	var planned: float = absf(velocity.x)
	if clip.id != ROLL_CLIP:
		planned *= rules.dodge_rate
	var kept: float = _speed_before * way - rules.slide_friction * delta
	velocity.x = way * maxf(planned, minf(kept, rules.run_speed))


func _can_drop() -> bool:
	return is_on_floor() and not _is_climbing() and _can_act()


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
