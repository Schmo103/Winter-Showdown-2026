class_name FighterController
extends PlatformerController2D
## The addon's platformer controller with what this game adds: sprinting backward at full speed,
## dropping through one-way platforms with down, and room for [ClimbControls] to move the body.

## How long a platform lets the body through, in seconds.
const DROP_TIME: float = 0.25
## Size of the space under the feet that is searched for platforms.
const FOOTPRINT: Vector2 = Vector2(22.0, 6.0)

## Does the climbing, if there is any. [ClimbControls] fills it in.
var climbing: ClimbControls

var _is_moving: bool = false
var _forced_side: float = 0.0
var _forced_left: float = 0.0
## The platforms the body drops through now.
var _dropped: Array[PhysicsBody2D] = []
var _drop_left: float = 0.0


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
	# The addon asks this to keep a body that backs away from running.
	_is_moving = true
	super(delta)
	_is_moving = false


func is_backing_away() -> bool:
	return not _is_moving and super()


## Steers to [param side] for [param seconds], whatever the player does. A jump off a wall gets
## away from it this way while the player still steers into it.
func force_direction(side: float, seconds: float) -> void:
	_forced_side = side
	_forced_left = seconds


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
