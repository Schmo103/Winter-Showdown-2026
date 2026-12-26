class_name WaveEnemy
extends Dummy
## An enemy of a wave. It is the [Dummy] with a kind of its own, and it is used again and again,
## because building a fighter takes too long to do it in a fight. [Crowd] says whom it goes for and
## when it is its turn.

const TEAM: int = 2
const FADE_IN: float = 0.35
const FADE_OUT: float = 0.6
## An enemy has much less health than a player, so its limbs hold this share of what theirs do.
const LIMBS_HOLD: float = 0.65
## How long the body lies there. It stops moving a while before.
const LIES_FOR: float = 3.6
const STILL_AFTER: float = 2.2
## Someone who waits for their turn comes this near, and follows again from this far away on.
const WAITS_AT: Vector2 = Vector2(150.0, 235.0)
## Enemies walk through each other. Those that stand still in the same place step apart.
const ELBOW_ROOM: float = 30.0
const STEP_APART_SPEED: float = 45.0

var kind: EnemyKind
## True while it is on the map, dead or alive.
var is_out: bool = false
## Whether it may attack now.
var has_turn: bool = false
var target: FighterController
## The last one who hurt it. Whoever bleeds to death died by their hand.
var last_attacker: FighterBody

var _dead_time: float = 0.0
var _fade: float = 0.0
var _look: String = ""
var _is_waiting: bool = false
var _layers: Vector2i = Vector2i.ZERO


func _ready() -> void:
	super()
	body.team = TEAM
	body.was_hit.connect(_remember_attacker)
	_layers = Vector2i(collision_layer, collision_mask)


## Turns it into [param new_kind]. Takes a moment if it has to look different.
func become(new_kind: EnemyKind) -> void:
	kind = new_kind
	var rules: CombatRules = _create_rules()
	body.rules = rules
	character.rules = rules
	character.scale = Vector2.ONE * kind.size
	var speed: PlatformerMovement = movement.duplicate()
	speed.walk_speed = Crowd.MOVEMENT.walk_speed * kind.speed
	speed.run_speed = Crowd.MOVEMENT.run_speed * kind.speed
	movement = speed
	brain.skill = kind.skill
	brain.reaction_time = kind.reaction_time
	brain.attack_pause = kind.attack_pause
	brain.mobility = kind.mobility
	brain.attacker_answers = Vector3(0.45, 0.1 * kind.skill, 0.2) * kind.answers * 1.3
	brain.combo_share = 0.7 * kind.skill
	brain.counter_share = 0.5 * kind.skill
	brain.kick_back_share = 0.4 * kind.skill
	brain.escape_share = 0.4 * kind.answers
	brain.defender_answers = Vector3(0.58, 0.2 * kind.skill, 0.1) * kind.answers * 1.1
	if not _look in kind.looks:
		_look = kind.looks.pick_random()
		character.definition = load(EnemyKind.path_of(_look))


func looks_like(other: EnemyKind) -> bool:
	return _look in other.looks


## Puts it on the map at [param place], whole.
func come_in(place: Vector2) -> void:
	process_mode = Node.PROCESS_MODE_INHERIT
	is_out = true
	last_attacker = null
	_dead_time = 0.0
	_fade = 0.0
	_is_waiting = false
	mode = Mode.STAND
	global_position = place
	velocity = Vector2.ZERO
	climbing.let_go()
	stamina.fill(stamina_rules)
	character.auto_animate = true
	character.modulate.a = 0.0
	body.add_to_group(FighterBody.GROUP)
	body.restore()
	reset_physics_interpolation()
	show()


## Takes it off the map until it is needed again.
func leave() -> void:
	is_out = false
	target = null
	opponent = null
	has_turn = false
	hide()
	mode = Mode.STAND
	# This also takes the fallen body away.
	body.restore()
	body.remove_from_group(FighterBody.GROUP)
	process_mode = Node.PROCESS_MODE_DISABLED


## Makes it go for [param new_target], or stand there for null.
func go_for(new_target: FighterController) -> void:
	if new_target == target:
		return
	target = new_target
	if target == null:
		opponent = null
		mode = Mode.STAND
		return
	face_off(target.get_node(^"Body") as FighterBody)
	mode = Mode.ATTACK


## Those who wait for their turn would only fill the screen with dots.
func shows_aim() -> bool:
	return has_turn and super()


func is_alive() -> bool:
	return is_out and not body.is_dead()


func _physics_process(delta: float) -> void:
	if body.is_dead():
		_lie(delta)
		return
	_fade = minf(_fade + delta / FADE_IN, 1.0)
	character.modulate.a = _fade
	_wait_for_turn()
	super(delta)


## Keeps its distance, blocking, while others are at it.
func _wait_for_turn() -> void:
	if target == null:
		return
	var gap: float = absf(target.global_position.x - global_position.x)
	var was_waiting: bool = _is_waiting
	if has_turn:
		_is_waiting = false
	elif absf(target.global_position.y - global_position.y) > FighterBrain.LEVEL_WITH:
		# Above or below them it would only stand there. It gets to where they are first.
		_is_waiting = false
	elif gap < WAITS_AT.x:
		_is_waiting = true
	elif gap > WAITS_AT.y:
		_is_waiting = false
	if was_waiting != _is_waiting or mode == Mode.STAND:
		mode = Mode.DEFEND if _is_waiting else Mode.ATTACK


## Steps a little to [param side], unless there is no ground.
func step_aside(side: float, delta: float) -> void:
	if not is_on_floor() or not character.can_act() or footwork.is_busy():
		return
	if _has_floor_at(side):
		move_and_collide(Vector2(side * STEP_APART_SPEED * delta, 0.0))


func _lie(delta: float) -> void:
	velocity = Vector2.ZERO
	_dead_time += delta
	if _dead_time >= STILL_AFTER:
		character.auto_animate = false
	character.modulate.a = clampf((LIES_FOR - _dead_time) / FADE_OUT, 0.0, 1.0)
	if _dead_time >= LIES_FOR:
		leave()


func _create_rules() -> CombatRules:
	var rules: CombatRules = Crowd.RULES.duplicate()
	rules.health = kind.health
	# Its kind already says how tough and how fast it is.
	rules.size_health = 0.0
	rules.size_burden = 0.0
	rules.huge_burden = 0.0
	rules.kind_damage *= kind.damage
	var limbs: PackedFloat32Array = rules.limb_strengths.duplicate()
	for zone: int in limbs.size():
		limbs[zone] *= kind.toughness * LIMBS_HOLD
	rules.limb_strengths = limbs
	if kind.is_boss:
		# Nobody kills a boss by cutting it down in two blows, or keeps kicking it over.
		rules.steady_time = 2.5
		rules.flinch_time *= 0.6
	return rules


func _remember_attacker(blow: Blow, _outcome: Vitals.Outcome, _was_blocked: bool) -> void:
	last_attacker = blow.attacker
