class_name FighterController
extends PlatformerController2D
## The addon's platformer controller with what this game adds: sprinting backward at full speed
## when no opponent is in front,
## dropping through one-way platforms with down, a slide that keeps its speed, and room for
## [ClimbControls] to move the body.
##
## Jump and down together roll the way the player steers, or slide in a run.
##
## It reads its buttons and its aim from [member pad] and nothing else, so it does not matter who
## presses them.

## How long a platform lets the body through, in seconds.
const DROP_TIME: float = 0.25
## Size of the space under the feet that is searched for platforms.
const FOOTPRINT: Vector2 = Vector2(22.0, 6.0)
const SLIDE_CLIP: StringName = &"slide"
const ROLL_CLIP: StringName = &"roll"
const DODGE_CLIPS: Array[StringName] = [ROLL_CLIP, &"dash", &"backstep"]
## Jump and down count as pressed together within this time, in seconds.
const TOGETHER: float = 0.08
## Down only drops through a platform after this time, in case the rest of a roll or slide follows.
## With a direction held it is more likely to, so that waits longer.
const DROP_WAIT: float = 0.08
const STEERING_DROP_WAIT: float = 0.15
## The moment of the slide clip when the body is all the way down.
const SLIDE_DOWN: float = 0.42
## Slower than this, in pixels per second, nothing is left of a slide.
const SLIDE_OVER: float = 20.0
## How far to the side a fighter looks at least who has to face someone, in pixels.
const LOOKS_AHEAD: float = 30.0

## What moves cost. Empty never tires.
@export var stamina_rules: StaminaRules

## What is left of the fighter's stamina, or null without [member stamina_rules].
var stamina: Stamina

## The buttons of this fighter. A [PlayerDevice] or the fighter itself presses them.
var pad: VirtualPad = VirtualPad.new()

## Share of its speed that the fighter loses to the armor it wears.
var burden: float = 0.0
## Speed of the run that a blow takes along, or 0.
var carried: float = 0.0
## True while an opponent is in front of the fighter, who then only backs away at a slow walk.
var faces_opponent: bool = false
## The character this fighter keeps facing wherever the pad aims, or null, see [LockOn].
var faced: Node2D

## True while a [FinisherPlay] moves the body.
var is_led: bool = false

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
## Seconds since a jump off the ground started.
var _since_jump: float = INF
## Seconds since down was pressed, or INF once it has done what it does by itself.
var _since_down: float = INF
## True while the body goes back to the ground to roll or slide, because down or the direction came
## just after jump.
var _is_diving: bool = false
var _was_climbing: bool = false
## True for a frame in which the jump button did something else than jump.
var _is_jump_taken: bool = false


func _ready() -> void:
	# The addon has other defaults, such as jumping with W, which climbs here.
	ControlLayout.add_to_input_map()
	if stamina_rules != null:
		stamina = Stamina.new(stamina_rules)
	super()


func _physics_process(delta: float) -> void:
	if is_led:
		return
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
	if movement is FighterMovement:
		(movement as FighterMovement).burden = burden
		(movement as FighterMovement).carried = carried
		(movement as FighterMovement).has_wings = _has_wings()
		(movement as FighterMovement).is_retreating = faces_opponent and is_backing_away()
	# The addon asks this to keep a body that backs away from running.
	_is_moving = not faces_opponent
	var stood: bool = is_on_floor()
	super(delta)
	_is_moving = false
	if (stood or is_on_floor()) and movement is FighterMovement and _has_wings():
		_air_dashes_left = (movement as FighterMovement).wing_air_dashes
	_is_jump_taken = false
	_was_climbing = is_climbing()
	if movement is FighterMovement:
		(movement as FighterMovement).is_coasting = false
		(movement as FighterMovement).vigor = 1.0
		(movement as FighterMovement).burden = 0.0
		(movement as FighterMovement).carried = 0.0
		(movement as FighterMovement).is_retreating = false
		(movement as FighterMovement).has_wings = false


## A fighter who is out of breath waits with everything that costs stamina. They can still block, but
## a blow gets partly through, see [method FighterBody.is_winded].
func can_start(clip: ActionClip) -> bool:
	if clip.id == ROLL_CLIP and not is_on_floor():
		return false
	return super(clip) and _has_breath_for(clip)


## Returns how fast the fighter climbs up, compared to a fresh one.
func get_climb_rate() -> float:
	return lerpf(stamina_rules.tired_climb, 1.0, stamina.vigor) if stamina != null else 1.0


## Wings carry a fighter higher and further in a jump or dash, but nobody flies.
func _can_glide(_on_floor: bool, _is_floating: bool, _jump_down: bool, _down_held: bool) -> bool:
	return false


func _has_wings() -> bool:
	return character != null and character.has_wings()


func is_backing_away() -> bool:
	return not _is_moving and super()


## Steers to [param side] for [param seconds], whatever the player does. A jump off a wall gets
## away from it this way while the player still steers into it.
func force_direction(side: float, seconds: float) -> void:
	_forced_side = side
	_forced_left = seconds


func jump() -> void:
	_since_jump = 0.0 if is_on_floor() else INF
	super()
	if movement is FighterMovement and _has_wings():
		velocity.y *= sqrt((movement as FighterMovement).wing_jump)


func _on_action_started(clip: ActionClip) -> void:
	if is_led:
		return
	super(clip)
	if stamina != null:
		stamina.pay(stamina_rules.cost_of(clip, character.definition), stamina_rules)


func _has_breath_for(clip: ActionClip) -> bool:
	if stamina == null or not stamina.is_out_of_breath:
		return true
	return stamina_rules.cost_of(clip, character.definition) <= 0.0


## Uses and refills stamina, and slows down a fighter who has none.
func _tire(delta: float) -> void:
	if stamina == null:
		return
	var is_guarding: bool = character != null and StaminaRules.is_guard(character.get_action())
	var drain: float = 0.0
	if is_climbing():
		drain = stamina_rules.climb if climbing.is_climbing_up() else 0.0
	elif is_guarding:
		drain = stamina_rules.guard if not stamina.is_out_of_breath else 0.0
	elif _is_sprinting() and not stamina.is_out_of_breath:
		drain = stamina_rules.run
	stamina.step(delta, drain, stamina_rules)
	if movement is FighterMovement:
		(movement as FighterMovement).vigor = stamina.vigor
		(movement as FighterMovement).tired_walk = stamina_rules.tired_walk


## Down gets onto a ladder from its top, or drops through a platform.
func _read_down(delta: float) -> void:
	_since_down += delta
	if _just_pressed(move_down_action):
		_since_down = 0.0
	var is_steering: bool = _axis() != 0.0 and not _is_sprinting()
	if is_inf(_since_down) or _since_down < (STEERING_DROP_WAIT if is_steering else DROP_WAIT):
		return
	_since_down = INF
	if _can_drop() and not (climbing != null and climbing.climb_down()):
		_drop()


## Jump rolls while down and a direction are held, or slides in a run. The three can come in any
## order.
func _read_jump(delta: float) -> void:
	_since_jump += delta
	var is_asked: bool = _pressed(move_down_action) and _axis() != 0.0
	if is_asked and _since_jump <= TOGETHER and velocity.y < 0.0 and _can_act():
		_is_diving = not is_on_floor() and not is_climbing()
	if _is_diving:
		if is_on_floor():
			_is_diving = false
			_play(SLIDE_CLIP if _is_sprinting() else ROLL_CLIP)
		else:
			velocity.y = movement.fast_fall_max_speed
			_jump_held = false
	if not _just_pressed(jump_action) or is_climbing() or _was_climbing:
		return
	if is_on_floor():
		_is_jump_taken = (
			is_asked and _can_act() and _play(SLIDE_CLIP if _is_sprinting() else ROLL_CLIP)
		)
	if _is_jump_taken:
		_since_down = INF


## Plays the clip called [param id] the way the player steers. Returns false if the character does
## not have it. One who is out of breath has it, but does nothing.
func _play(id: StringName) -> bool:
	var clip: ActionClip = null
	if character != null and character.definition != null:
		clip = character.definition.find_action(id)
	if clip == null:
		return false
	if not _has_breath_for(clip):
		return true
	var side: float = _axis()
	character.play_action(clip, side if side != 0.0 else signf(velocity.x))
	return true


func _is_sprinting() -> bool:
	if not is_on_floor() or not _pressed(run_action):
		return false
	return _axis() * velocity.x > 0.0 and absf(velocity.x) > movement.walk_speed


func is_climbing() -> bool:
	return climbing != null and climbing.is_climbing()


func _can_act() -> bool:
	return character == null or character.can_act()


func _just_pressed(action: StringName) -> bool:
	if _is_jump_taken and action == jump_action:
		return false
	return input_enabled and pad.is_just_pressed(action)


func _pressed(action: StringName) -> bool:
	return input_enabled and pad.is_pressed(action)


func _strength(action: StringName) -> float:
	return pad.get_strength(action)


## Faces and looks to where the pad aims.
func _aim_at_pointer() -> void:
	if character == null:
		return
	character.motion.has_look_target = pad.has_aim
	if not pad.has_aim:
		character.aim = 0.0
		return
	var place: Vector2 = pad.aim
	if is_instance_valid(faced):
		var there: float = faced.global_position.x - global_position.x
		var ahead: float = absf(pad.aim.x - global_position.x)
		if absf(there) > POINTER_MARGIN and there * (pad.aim.x - global_position.x) <= 0.0:
			place.x = global_position.x + signf(there) * maxf(ahead, LOOKS_AHEAD)
	character.motion.look_target = place
	var way: Vector2 = place - global_position
	if absf(way.x) > POINTER_MARGIN + absf(way.y) * STEEP_MARGIN:
		character.aim = way.x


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
	if carried != 0.0 and on_floor:
		velocity.x = carried
		return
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
	if not clip.id in DODGE_CLIPS:
		return
	var further: float = rules.wing_dash if _has_wings() and clip.id != ROLL_CLIP else 1.0
	if not on_floor:
		velocity.x *= further
		return
	var way: float = signf(velocity.x)
	if way == 0.0 and _axis() * _speed_before >= 0.0:
		# The clip is still drawing up for it.
		way = signf(_speed_before)
	var planned: float = absf(velocity.x)
	if clip.id != ROLL_CLIP:
		planned *= rules.dodge_rate * further
	var kept: float = _speed_before * way - rules.slide_friction * delta
	velocity.x = way * maxf(planned, minf(kept, rules.run_speed))


func _can_drop() -> bool:
	return is_on_floor() and not is_climbing() and _can_act()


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
