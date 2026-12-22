class_name Dummy
extends CharacterBody2D
## Someone to fight. It turns to its opponent and stands there, attacks, or defends itself, and
## gets up again after it was killed.
##
## [FighterBrain] decides what it does, and this presses the buttons: it has the same blows,
## blocks, parries, steps and stamina as the player.

enum Mode { STAND, ATTACK, DEFEND }

const MODE_NAMES: Dictionary[Mode, String] = {
	Mode.STAND: "stands still", Mode.ATTACK: "attacks", Mode.DEFEND: "defends itself"
}
const BACKSTEP: StringName = &"backstep"

@export var mode: Mode = Mode.STAND:
	set(value):
		mode = value
		if is_node_ready():
			brain.is_attacker = mode == Mode.ATTACK
			brain.reset()
			_lower_guard()
## Who it turns to.
@export var opponent: Node2D
## Time until it gets up again. 0 leaves it lying.
@export_range(0.0, 60.0, 0.5, "suffix:s") var get_up_time: float = 5.0
@export_range(0.0, 1000.0, 5.0, "suffix:px/s") var walk_speed: float = 150.0
@export_range(0.0, 1000.0, 5.0, "suffix:px/s") var guarded_speed: float = 75.0
## How fast it gets to its walking speed.
@export_range(0.0, 10000.0, 10.0, "suffix:px/s²") var acceleration: float = 1100.0
@export var stamina_rules: StaminaRules

var stamina: Stamina

var _down_time: float = 0.0
var _gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
## True while the blow that is playing was not held back yet.
var _is_telling: bool = false
## Whether it held the block button a tick ago. Only pressing it again can parry.
var _was_blocking: bool = false

@onready var brain: FighterBrain = $Brain
@onready var character: DamageableCharacter = $Character
@onready var body: FighterBody = $Body
@onready var _start: Vector2 = position
@onready var _book: AttackBook = body.rules.attacks


func _ready() -> void:
	if stamina_rules != null:
		stamina = Stamina.new(stamina_rules)
	character.action_started.connect(_on_action_started)
	var other: FighterBody = null
	if opponent != null:
		other = opponent.get_node_or_null(^"Body") as FighterBody
	brain.meet(body, other)
	brain.is_attacker = mode == Mode.ATTACK


func _physics_process(delta: float) -> void:
	if body.is_dead():
		velocity = Vector2.ZERO
		_down_time += delta
		if get_up_time > 0.0 and _down_time >= get_up_time:
			get_up()
		return
	velocity.y += _gravity * delta
	_tire(delta)
	var walk: float = 0.0
	if opponent != null:
		_face_opponent()
		if mode != Mode.STAND:
			brain.think(delta, _energy())
			character.motion.look_target = brain.mouse
			walk = _press_buttons()
	velocity.x = move_toward(velocity.x, walk, acceleration * delta)
	if character.is_action_moving_body():
		velocity.x = character.plan_action_velocity(delta).x
	move_and_slide()


## Puts it back where it started, whole.
func get_up() -> void:
	_down_time = 0.0
	position = _start
	velocity = Vector2.ZERO
	brain.reset()
	if stamina != null:
		stamina.fill(stamina_rules)
	reset_physics_interpolation()
	body.restore()


func _face_opponent() -> void:
	var gap: float = opponent.global_position.x - global_position.x
	if absf(gap) > 8.0 and character.can_act():
		character.aim = gap
	character.motion.look_target = opponent.global_position - Vector2(0.0, 60.0)
	if mode != Mode.STAND and brain.mouse != Vector2.ZERO:
		character.motion.look_target = brain.mouse
	character.motion.has_look_target = true


## Does what the brain wants, as far as it can. Returns the speed to walk at.
func _press_buttons() -> float:
	_hold_back()
	if brain.blocks:
		_raise_guard()
	else:
		_lower_guard()
	_was_blocking = brain.blocks
	if character.can_act() and not body.is_staggered() and _has_breath():
		if brain.blow != FighterBrain.NO_BLOW:
			_strike(brain.blow)
		elif brain.steps_back and is_on_floor() and _has_floor_behind():
			character.play_action(character.definition.find_action(BACKSTEP))
	var side: float = signf(opponent.global_position.x - global_position.x) * brain.walk
	if side == 0.0 or not character.can_act() and not body.is_guarding():
		return 0.0
	if not _has_floor_at(side):
		return 0.0
	var speed: float = guarded_speed if body.is_guarding() else walk_speed
	if stamina != null and stamina_rules != null:
		speed *= lerpf(stamina_rules.tired_walk, 1.0, stamina.vigor)
	return side * speed


func _strike(kind: AttackBook.Kind) -> void:
	var clip: ActionClip = _book.find_attack(character.definition, kind)
	if clip != null:
		character.play_action(clip)


## Stops at the top of a blow for a moment.
func _hold_back() -> void:
	var clip: ActionClip = character.get_action()
	if not _is_telling or clip == null or not clip.strikes():
		return
	if character.get_action_time() >= clip.strike_from * 0.85:
		_is_telling = false
		character.pause_action(brain.tell)


func _raise_guard() -> void:
	var wanted: ActionClip = _book.find_guard(character.definition)
	var clip: ActionClip = character.get_action()
	if wanted == null or clip == wanted or not character.can_act() or not _has_breath():
		return
	if not _was_blocking:
		body.parry.press(body.rules)
	character.play_action(wanted)


func _lower_guard() -> void:
	if body.is_guarding():
		character.stop_action()


func _on_action_started(clip: ActionClip) -> void:
	_is_telling = clip.strikes() and brain.wants_tell()
	if stamina != null:
		stamina.pay(stamina_rules.cost_of(clip, character.definition), stamina_rules)


func _has_breath() -> bool:
	return stamina == null or not stamina.is_out_of_breath


## Returns the share of its stamina that is left.
func _energy() -> float:
	if stamina == null:
		return 1.0
	return 0.0 if stamina.is_out_of_breath else stamina.amount / stamina_rules.most


func _tire(delta: float) -> void:
	if stamina == null:
		return
	stamina.step(delta, stamina_rules.guard if body.is_guarding() else 0.0, stamina_rules)
	if stamina.is_out_of_breath:
		_lower_guard()


func _has_floor_behind() -> bool:
	return _has_floor_at(-signf(opponent.global_position.x - global_position.x) * 3.0)


## Returns whether it can go [param side] without walking off or into something.
func _has_floor_at(side: float) -> bool:
	var ahead: Transform2D = global_transform.translated(Vector2(side * 18.0, 0.0))
	if test_move(global_transform, Vector2(side * 18.0, 0.0)):
		return false
	return test_move(ahead, Vector2(0.0, 24.0))
