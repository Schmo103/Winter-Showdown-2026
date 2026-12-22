class_name Dummy
extends CharacterBody2D
## Someone to practice on. It turns to the player, stands there, guards or hits back, and gets
## up again after it was killed.

enum Mode { STAND, GUARD, FIGHT }

const MODE_NAMES: Dictionary[Mode, String] = {
	Mode.STAND: "stands still", Mode.GUARD: "guards", Mode.FIGHT: "fights back"
}

@export var mode: Mode = Mode.STAND
## Who it turns to.
@export var opponent: Node2D
## Time until it gets up again. 0 leaves it lying.
@export_range(0.0, 60.0, 0.5, "suffix:s") var get_up_time: float = 5.0
@export_range(0.0, 1000.0, 5.0, "suffix:px/s") var walk_speed: float = 90.0
## How near it comes to hit, and how long it waits between blows.
@export_range(0.0, 500.0, 1.0, "suffix:px") var reach: float = 62.0
@export_range(0.0, 10.0, 0.1, "suffix:s") var attack_pause: float = 1.1

var _wait: float = 0.0
var _down_time: float = 0.0
var _gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")

@onready var character: DamageableCharacter = $Character
@onready var body: FighterBody = $Body
@onready var _start: Vector2 = position


func _physics_process(delta: float) -> void:
	if body.is_dead():
		velocity = Vector2.ZERO
		_down_time += delta
		if get_up_time > 0.0 and _down_time >= get_up_time:
			get_up()
		return
	velocity.y += _gravity * delta
	velocity.x = 0.0
	if opponent != null:
		_face_opponent()
		_act(delta)
	if character.is_action_moving_body():
		velocity.x = character.plan_action_velocity(delta).x
	move_and_slide()


## Puts it back where it started, whole.
func get_up() -> void:
	_down_time = 0.0
	position = _start
	velocity = Vector2.ZERO
	reset_physics_interpolation()
	body.restore()


func _face_opponent() -> void:
	var gap: Vector2 = opponent.global_position - global_position
	if absf(gap.x) > 8.0 and character.can_act():
		character.aim = gap.x
	character.motion.look_target = opponent.global_position + Vector2(0.0, -62.0)
	character.motion.has_look_target = true


func _act(delta: float) -> void:
	var clip: ActionClip = character.get_action()
	if mode != Mode.GUARD and clip != null and clip.kind == ActionClip.Kind.DEFENSE:
		character.stop_action()
	if mode == Mode.GUARD and clip == null:
		_raise_guard()
	if mode != Mode.FIGHT or clip != null:
		return
	var gap: float = opponent.global_position.x - global_position.x
	if absf(gap) > reach:
		velocity.x = signf(gap) * walk_speed
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = attack_pause
		_attack()


func _raise_guard() -> void:
	var known: Array[ActionClip] = character.definition.get_shield_actions()
	known.append_array(character.definition.get_weapon_actions())
	for clip: ActionClip in known:
		if clip.kind == ActionClip.Kind.DEFENSE:
			character.play_action(clip)
			return


func _attack() -> void:
	var kind: AttackBook.Kind = AttackBook.Kind.values().pick_random()
	var known: Array[ActionClip] = body.rules.attacks.find_clips(character.definition, kind)
	if not known.is_empty():
		character.play_action(known[0])
