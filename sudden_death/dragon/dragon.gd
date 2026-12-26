class_name Dragon
extends CharacterBody2D
## A dragon of [SuddenDeath]. It circles over the players, breathes fire at them and swoops down with its claws.
## After that it has to land and catch its breath, and that is when it can be hit.
##
## [method train] says how good it is at that. It is used again and again, like a [WaveEnemy].

signal fell

enum State {
	AWAY, COMES, ROARS, CIRCLES, KINDLES, BREATHES, AIMS, SWOOPS, LANDS, RESTS, SNAPS, BITES, RISES, DIES, LEAVES,
}

const RULES: CombatRules = preload("res://combat/combat_rules.tres")
const GROUND: int = 1
const HEALTH: float = 170.0
const HEALTH_PER_STAGE: float = 14.0
const DAMAGE_PER_STAGE: float = 0.08
## Where it circles, from the feet of whom it is after, in pixels, and how much closer it comes than that.
const CIRCLES_AT: Vector2 = Vector2(185.0, -150.0)
const HIGHEST: float = -330.0
const COMES_FROM: Vector2 = Vector2(620.0, -330.0)
const FLIES: float = 330.0
## How hard it steers.
const STEERS: float = 3.2
## Seconds between two attacks, for the clumsiest and for the cleverest.
const PAUSE: Vector2 = Vector2(1.7, 0.7)
const ROARS_FOR: float = 1.25
const KINDLES_FOR: Vector2 = Vector2(0.85, 0.5)
const BREATHES_FOR: float = 1.35
## The fire lands this far in front of them at first and goes on this fast, in pixels.
const FIRE_STARTS: float = 95.0
const FIRE_MOVES: Vector2 = Vector2(150.0, 215.0)
## Nobody burns more often than this.
const BURNS_EVERY: float = 0.6
const FIRE_DAMAGE: float = 15.0
const FIRE_PUSH: float = 150.0
const AIMS_FOR: Vector2 = Vector2(0.65, 0.38)
const SWOOPS_AT: Vector2 = Vector2(470.0, 640.0)
## How far past them a swoop goes up again, and how near the claws have to come.
const PAST: float = 230.0
const CLAWS_REACH: float = 34.0
const CLAW_DAMAGE: float = 24.0
const CLAW_PUSH: float = 330.0
## How many attacks it has the breath for, and how long it rests then.
const BREATH: Vector2 = Vector2(2.0, 4.0)
const RESTS_FOR: Vector2 = Vector2(3.6, 2.2)
## How long it lies there after somebody parried its claws.
const STUNNED_FOR: float = 3.4
## How far from where it lands it starts to brake.
const BRAKES_AT: float = 130.0
const STANDS_FROM: float = 60.0
## It gets there at least this fast.
const SETTLES: float = 70.0
const RESTS_BESIDE: float = 85.0
const ROOM_TO_LAND: float = 60.0
## Losing this share of its health while it rests is enough to make it fly up again.
const HAS_ENOUGH: float = 0.4
## From this cleverness on it snaps at whoever stands in front of it while it rests.
const SNAPS_FROM: float = 0.35
const SNAPS_FOR: float = 0.42
const BITES_FOR: float = 0.24
## Its jaws begin to close at this share of a bite.
const SHUTS_AT: float = 0.35
const BITE_REACH: float = 40.0
const BITE_DAMAGE: float = 20.0
const NOTICES_AT: Vector2 = Vector2(135.0, 80.0)
const GRAVITY: float = 700.0
const LIES_FOR: float = 4.0
const BOUNCES_FROM: float = 200.0
const BOUNCE: float = 0.3
const FADES_FOR: float = 0.7
## How stiffly it goes from one pose to the next, and below 1 how much it swings past that.
const POSES: float = 9.0
const POSES_QUICKLY: float = 17.0
const SWINGS: float = 0.72
## Seconds it takes to turn around, and how long somebody has to be behind it for that.
const TURNS_FOR: float = 0.62
const TURNS_FAST: float = 0.44
const NOTICES_AFTER: float = 0.1
const IS_BEHIND: float = 30.0
## How long it bends its legs before it takes off, and how fast it leaps up then.
const CROUCHES_FOR: float = 0.3
const LEAPS_WITH: float = 430.0
const LEAPS_FOR: float = 0.75

@export var look: CharacterDefinition

## Whether it wants to be seen, because it is about to do something or can be hit.
var is_near: bool:
	get:
		return is_alive() and state not in [State.COMES, State.LEAVES]
## Whom it can go for.
var bodies: Array[FighterBody] = []
var level: LevelMap
var effects: FinisherEffects:
	set(value):
		effects = value
		fire = DragonFire.new(value)
var fire: DragonFire
var state: State = State.AWAY
## From 0 to 1, how quick and clever it is.
var wits: float = 0.0

var _age: float = 0.0
var _target: FighterBody
var _side: float = 1.0
var _wait: float = 0.0
var _breath: int = 2
var _last_attack: State = State.AWAY
var _goal: Vector2
var _swoop: PackedVector2Array = []
var _swoop_time: float = 0.0
var _rest: float = 0.0
var _health_before: float = 0.0
var _damage: float = 1.0
var _touched: Dictionary[FighterBody, float] = {}
var _posture: DragonPosture = DragonPosture.new()
## Where the posture goes to.
var _pose: DragonPosture = DragonPosture.new()
## What its blows are done with. They have no clip of their own.
var _weapon: ActionClip = ActionClip.new()
## The side it faces or is turning to, and how long it has wanted to face the other one.
var _faces: float = 1.0
var _wants: float = 1.0
var _behind_for: float = 0.0
var _has_hit_ground: bool = false

@onready var character: DragonCharacter = $Character
@onready var body: DragonBody = $Body


func _enter_tree() -> void:
	# Its own layer, because it moves by itself.
	var own: CharacterDefinition = look.duplicate() as CharacterDefinition
	var layer: DragonFlightLayer = DragonFlightLayer.new()
	layer.posture = _posture
	own.own_layers = [layer] as Array[MotionLayer]
	var drawing: DragonCharacter = $Character
	drawing.definition = own
	drawing.posture = _posture


func _ready() -> void:
	_weapon.id = &"dragon"
	body.died.connect(_on_died)
	body.was_hit.connect(_on_hit)
	leave()


## Makes it as strong as it should be in [param stage] of sudden death, counted from 0, against
## [param players] of them.
func train(stage: int, players: int) -> void:
	sharpen(stage)
	var rules: CombatRules = RULES.duplicate()
	rules.health = (HEALTH + HEALTH_PER_STAGE * stage) * (1.0 + 0.2 * (players - 2))
	rules.size_health = 0.0
	rules.bleeding = RULES.bleeding * 0.4
	var limbs: PackedFloat32Array = rules.limb_strengths.duplicate()
	limbs.fill(0.0)
	rules.limb_strengths = limbs
	body.rules = rules
	character.rules = rules


## Makes one that is there already quicker and cleverer.
func sharpen(stage: int) -> void:
	wits = clampf((stage - 1) / 6.0, 0.0, 1.0)
	_damage = 1.0 + DAMAGE_PER_STAGE * stage


func is_alive() -> bool:
	return state != State.AWAY and not body.is_dead()


## Returns whether it is on the ground, where fighters get at it.
func is_down_here() -> bool:
	return is_alive() and state in [State.RESTS, State.SNAPS, State.BITES]


## Flies in from the side.
func come() -> void:
	_target = _pick_target()
	if _target == null:
		return
	process_mode = Node.PROCESS_MODE_INHERIT
	show()
	modulate.a = 1.0
	character.auto_animate = true
	body.add_to_group(FighterBody.GROUP)
	body.restore()
	_side = 1.0 if randf() < 0.5 else -1.0
	global_position = _target.character.global_position + COMES_FROM * Vector2(_side, 1.0)
	velocity = Vector2.ZERO
	_faces = -_side
	character.aim = _faces
	_pose.copy(DragonPosture.new())
	_posture.copy(_pose)
	_breath = _pick_breath()
	_go(State.COMES)
	reset_physics_interpolation()


## Flies off, after the round is over.
func fly_away() -> void:
	if is_alive() and state != State.LEAVES:
		_side = signf(global_position.x) if global_position.x != 0.0 else 1.0
		_go(State.LEAVES)


## Takes it off the map.
func leave() -> void:
	state = State.AWAY
	hide()
	collision_mask = 0
	body.remove_from_group(FighterBody.GROUP)
	process_mode = Node.PROCESS_MODE_DISABLED


func _physics_process(delta: float) -> void:
	_age += delta
	for who: FighterBody in _touched.keys():
		_touched[who] -= delta
		if _touched[who] <= 0.0:
			_touched.erase(who)
	if state not in [State.DIES, State.LEAVES] and (_target == null or _target.is_dead()):
		_target = _pick_target()
		if _target == null:
			fly_away()
	call(_STEPS[state], delta)
	_step_turn(delta)
	_strike_pose(delta)


const _STEPS: Dictionary[State, StringName] = {
	State.COMES: &"_step_coming", State.ROARS: &"_step_roar", State.CIRCLES: &"_step_circling",
	State.KINDLES: &"_step_kindling", State.BREATHES: &"_step_breath", State.AIMS: &"_step_aiming",
	State.SWOOPS: &"_step_swoop", State.LANDS: &"_step_landing", State.RESTS: &"_step_rest",
	State.SNAPS: &"_step_snap", State.BITES: &"_step_bite", State.RISES: &"_step_rising",
	State.DIES: &"_step_death", State.LEAVES: &"_step_leaving",
}


func _go(to: State) -> void:
	state = to
	_age = 0.0
	collision_mask = GROUND if to in [State.RESTS, State.SNAPS, State.BITES, State.DIES] else 0


# ---- In the air

func _step_coming(delta: float) -> void:
	_fly_to(_find_place(), FLIES * 1.3, delta)
	_look_at_target()
	if global_position.distance_to(_find_place()) < 60.0 or _age > 3.0:
		_go(State.ROARS)


func _step_roar(delta: float) -> void:
	_fly_to(_find_place(), 60.0, delta)
	_look_at_target()
	if _age >= ROARS_FOR:
		_start_circling()


func _start_circling() -> void:
	_wait = lerpf(PAUSE.x, PAUSE.y, wits) * randf_range(0.8, 1.25)
	if randf() < 0.45:
		_side = -_side
	_go(State.CIRCLES)


func _step_circling(delta: float) -> void:
	_fly_to(_find_place(), FLIES, delta)
	_look_at_target()
	if is_turning():
		return
	if _age < _wait or global_position.distance_to(_find_place()) > 120.0 and _age < _wait + 1.6:
		return
	if _breath <= 0:
		_start_landing()
		return
	_breath -= 1
	var attack: State = State.KINDLES if randf() < 0.55 else State.AIMS
	if attack == _last_attack:
		attack = State.KINDLES if randf() < 0.5 else State.AIMS
	_last_attack = attack
	_target = _pick_target()
	_go(attack)


func _step_kindling(delta: float) -> void:
	_fly_to(global_position, 0.0, delta)
	_look_at_target()
	if _age > 0.2 and Engine.get_physics_frames() % 4 == 0:
		fire.kindle(_get_mouth(), _get_way_of_head())
	if _age < lerpf(KINDLES_FOR.x, KINDLES_FOR.y, wits) or is_turning():
		return
	var there: Vector2 = _target.character.global_position
	# It starts between the two of them and sweeps on over them.
	_goal = there + Vector2(-_get_side_of(there.x) * FIRE_STARTS, 0.0)
	fire.start()
	_go(State.BREATHES)


func _step_breath(delta: float) -> void:
	_fly_to(global_position, 0.0, delta)
	var there: Vector2 = _target.character.global_position
	var way: float = _get_side_of(there.x)
	if wits > 0.3 and _age > 0.25:
		# A clever one comes back for whoever got past the fire.
		way = signf(there.x - _goal.x)
	_goal.x += way * lerpf(FIRE_MOVES.x, FIRE_MOVES.y, wits) * delta
	_goal.y = move_toward(_goal.y, there.y, 200.0 * delta)
	var mouth: Vector2 = _get_mouth()
	_turn_to(_goal.x)
	_pose.look = clampf(_angle_to(_goal), -0.4, 1.1)
	fire.step(delta, mouth, _goal)
	for who: FighterBody in bodies:
		if who.can_be_hit() and not _touched.has(who):
			var middle: Vector2 = who.get_zone_place(BodyZone.Id.TORSO)
			if fire.touches(middle, 6.0) or fire.touches(who.get_zone_place(BodyZone.Id.NEAR_SHIN), 2.0):
				_touched[who] = BURNS_EVERY
				_strike(who, middle, (_goal - mouth).normalized(), FIRE_DAMAGE, 0.0, FIRE_PUSH)
	if _age >= BREATHES_FOR:
		_start_circling()


func _step_aiming(delta: float) -> void:
	var up: Vector2 = Vector2(-_get_side_of(_target.character.global_position.x) * 40.0, -26.0)
	_fly_to(global_position + up, 70.0, delta)
	_look_at_target()
	if _age < lerpf(AIMS_FOR.x, AIMS_FOR.y, wits) or is_turning():
		return
	var there: Vector2 = _target.character.global_position
	# A clever one goes to where they will be.
	there.x += clampf(_target.get_velocity().x * 0.35 * wits, -90.0, 90.0)
	var side: float = _get_side_of(there.x)
	# The claws are a little in front of its middle, and lowest in the middle of the curve.
	var lowest: Vector2 = Vector2(there.x - side * 20.0, there.y - 26.0)
	var end: Vector2 = Vector2(there.x + side * PAST, there.y + CIRCLES_AT.y)
	_swoop = [global_position, lowest * 2.0 - (global_position + end) * 0.5, end]
	_swoop_time = (global_position.distance_to(lowest) + lowest.distance_to(end)) / lerpf(
		SWOOPS_AT.x, SWOOPS_AT.y, wits
	)
	_side = side
	_turn_to(end.x)
	_go(State.SWOOPS)


func _step_swoop(delta: float) -> void:
	var share: float = minf(_age / _swoop_time, 1.0)
	var there: Vector2 = _swoop[0].lerp(_swoop[1], share).lerp(_swoop[1].lerp(_swoop[2], share), share)
	velocity = (there - global_position) / delta
	move_and_slide()
	var claws: Vector2 = _get_claws()
	for who: FighterBody in bodies:
		if not who.can_be_hit() or _touched.has(who):
			continue
		var near: Vector2 = who.nearest_to(claws)
		if near.distance_to(claws) > CLAWS_REACH:
			continue
		_touched[who] = _swoop_time
		var blow: Blow = _strike(who, near, velocity.normalized(), 0.0, CLAW_DAMAGE, CLAW_PUSH)
		if blow.result == Blow.Result.PARRIED:
			_start_landing()
			_rest = STUNNED_FOR
			return
	if share >= 1.0:
		_start_circling()


func _step_rising(delta: float) -> void:
	if _age < CROUCHES_FOR:
		_stand()
		return
	if _age - delta < CROUCHES_FOR:
		velocity = Vector2(0.0, -LEAPS_WITH)
		_raise_dust(3)
	velocity.y = lerpf(velocity.y, -90.0, 1.0 - exp(-3.0 * delta))
	move_and_slide()
	if _age > LEAPS_FOR:
		_start_circling()


func _step_leaving(delta: float) -> void:
	_turn_to(global_position.x + _side * 100.0)
	_fly_to(global_position + Vector2(_side * 300.0, -190.0), FLIES * 1.5, delta)
	if _age > 2.4:
		leave()


# ---- On the ground

func _start_landing() -> void:
	var there: Vector2 = _target.character.global_position if _target != null else global_position
	var side: float = -_get_side_of(there.x)
	var ground: LevelMap.Floor = level.floor_below(Vector2(there.x, there.y - 4.0))
	if ground == null or ground.right - ground.left < ROOM_TO_LAND * 3.0:
		ground = level.floor_below(Vector2(clampf(there.x, -300.0, 300.0), there.y + 20.0))
	if ground == null:
		_breath = 1
		_start_circling()
		return
	var x: float = there.x + side * RESTS_BESIDE
	x = clampf(x, ground.left + ROOM_TO_LAND, ground.right - ROOM_TO_LAND)
	_goal = Vector2(x, ground.height_at(x))
	_rest = lerpf(RESTS_FOR.x, RESTS_FOR.y, wits)
	_go(State.LANDS)


func _step_landing(delta: float) -> void:
	_fly_to(_goal, FLIES * 0.8, delta)
	global_position = global_position.move_toward(_goal, SETTLES * delta)
	global_position.y = minf(global_position.y, _goal.y)
	_look_at_target()
	if global_position.distance_to(_goal) < 3.0 or _age > 2.5:
		global_position = _goal
		velocity = Vector2.ZERO
		_health_before = body.vitals.health
		_raise_dust(4)
		_posture.planted = maxf(_posture.planted, 0.8)
		_posture.push(&"crouch", 11.0)
		_go(State.RESTS)


func _step_rest(delta: float) -> void:
	_rest -= delta
	_stand()
	var lost: float = _health_before - body.vitals.health
	if _rest <= 0.0 or lost > body.get_most_health() * HAS_ENOUGH:
		_breath = _pick_breath()
		_go(State.RISES)
	elif wits >= SNAPS_FROM and _age > 0.7 and _find_near() != null:
		_target = _find_near()
		_turn_to(_target.character.global_position.x)
		_go(State.SNAPS)


func _step_snap(delta: float) -> void:
	_rest -= delta
	_stand()
	if _age >= SNAPS_FOR and not is_turning():
		_go(State.BITES)


func _step_bite(delta: float) -> void:
	_rest -= delta
	_stand()
	var mouth: Vector2 = _get_mouth()
	for who: FighterBody in bodies:
		if who.can_be_hit() and not _touched.has(who):
			var near: Vector2 = who.nearest_to(mouth)
			if near.distance_to(mouth) <= BITE_REACH:
				_touched[who] = 0.6
				_strike(who, near, Vector2(character.get_facing(), 0.1), 0.0, BITE_DAMAGE, CLAW_PUSH)
	if _age >= BITES_FOR:
		_go(State.RESTS)


func _stand() -> void:
	velocity = Vector2(0.0, 60.0)
	move_and_slide()


func _step_death(delta: float) -> void:
	var was_flying: bool = not is_on_floor()
	var fell_with: float = velocity.y
	velocity.x = move_toward(velocity.x, 0.0, 260.0 * delta)
	velocity.y += GRAVITY * delta
	move_and_slide()
	if is_on_floor() and was_flying:
		_raise_dust(5)
		_has_hit_ground = true
		if fell_with > BOUNCES_FROM:
			velocity.y = -fell_with * BOUNCE
	modulate.a = clampf((LIES_FOR - _age) / FADES_FOR, 0.0, 1.0)
	if _age >= LIES_FOR:
		leave()


func _on_died() -> void:
	velocity = velocity.limit_length(220.0)
	_has_hit_ground = false
	_go(State.DIES)
	fell.emit()


# ---- What it does to them

func _strike(
	who: FighterBody, place: Vector2, way: Vector2, blunt: float, cut: float, push: float
) -> Blow:
	var blow: Blow = Blow.new()
	blow.attacker = body
	blow.clip = _weapon
	blow.kind = AttackBook.Kind.OVERHEAD
	var zone: BodyZone = who.find_zone_at(place, 12.0)
	blow.zone = zone.id if zone != null else BodyZone.Id.TORSO
	blow.point = place
	blow.direction = way
	blow.normal = -way
	blow.along = way.orthogonal()
	blow.speed = who.rules.reference_speed
	blow.blunt = blunt * _damage
	blow.cut = cut * _damage
	blow.push = push
	# Any guard that is turned toward it will do.
	blow.stopped_by = who.stance
	who.take(blow)
	return blow


func _pick_target() -> FighterBody:
	var alive: Array[FighterBody] = bodies.filter(func(who: FighterBody) -> bool: return not who.is_dead())
	return alive.pick_random() if not alive.is_empty() else null


func _pick_breath() -> int:
	return roundi(lerpf(BREATH.x, BREATH.y, wits))


## Returns whoever stands right in front of it, or null.
func _find_near() -> FighterBody:
	for who: FighterBody in bodies:
		var gap: Vector2 = (who.character.global_position - global_position).abs()
		if not who.is_dead() and gap.x < NOTICES_AT.x and gap.y < NOTICES_AT.y:
			return who
	return null


# ---- Its body

## Returns where it circles now.
func _find_place() -> Vector2:
	var there: Vector2 = _target.character.global_position if _target != null else global_position
	var drift: Vector2 = Vector2(sin(_age * 1.7) * 34.0, sin(_age * 2.3) * 13.0)
	var place: Vector2 = there + CIRCLES_AT * Vector2(_side, 1.0) + drift
	place.y = maxf(place.y, HIGHEST)
	return place


func _fly_to(place: Vector2, speed: float, delta: float) -> void:
	var wanted: Vector2 = ((place - global_position) * 2.6).limit_length(speed)
	velocity = velocity.lerp(wanted, 1.0 - exp(-STEERS * delta))
	move_and_slide()


## Returns the side that [param x] is on, 1 or -1.
func _get_side_of(x: float) -> float:
	return 1.0 if x >= global_position.x else -1.0


## Wants to face [param x]. It only turns around for something that stays behind it.
func _turn_to(x: float) -> void:
	_wants = _get_side_of(x) if absf(x - global_position.x) > IS_BEHIND else _faces


func is_turning() -> bool:
	return _posture.turn > 0.0


## Returns how many seconds are left until it bites, while it draws back for that.
func get_snap_left() -> float:
	return maxf(SNAPS_FOR - _age, get_turn_left())


## Returns how many seconds it takes until it has turned around, 0 if it is not turning.
func get_turn_left() -> float:
	return (1.0 - _posture.turn) * _get_turn_time() if is_turning() else 0.0


func _get_turn_time() -> float:
	return TURNS_FAST if state in [State.AIMS, State.SNAPS, State.BREATHES] else TURNS_FOR


func _step_turn(delta: float) -> void:
	if is_turning():
		_posture.turn += delta / _get_turn_time()
		if DragonTurn.is_past_middle(_posture.turn):
			character.aim = _faces
		if _posture.turn >= 1.0:
			_posture.turn = 0.0
	elif state != State.DIES and _wants != _faces:
		_behind_for += delta
		if _behind_for >= NOTICES_AFTER:
			_behind_for = 0.0
			_faces = _wants
			_posture.turn = 0.001
	else:
		_behind_for = 0.0


## It winces, and more on the ground, where it has nothing else to do.
func _on_hit(blow: Blow, _outcome: Vitals.Outcome, _is_blocked: bool) -> void:
	var side: float = signf(blow.direction.x) * _faces
	_posture.push(&"coil", 9.0)
	_posture.push(&"stretch", -7.0)
	_posture.push(&"pitch", -1.6 if side < 0.0 else 1.2)
	_posture.push(&"lunge", 5.0 * side)
	_posture.push(&"jaw", 14.0)
	_posture.push(&"perch", -5.0)


func _look_at_target() -> void:
	if _target == null:
		return
	var there: Vector2 = _target.character.global_position + Vector2(0.0, -50.0)
	_turn_to(there.x)
	_pose.look = clampf(_angle_to(there), -0.3, 0.9)


## Returns how far below straight ahead [param place] is, seen from the head, in radians.
func _angle_to(place: Vector2) -> float:
	var way: Vector2 = place - character.get_bone(&"head").global_position
	return atan2(way.y, absf(way.x))


func _get_mouth() -> Vector2:
	return character.get_bone(&"jaw").to_global(Vector2(12.0, -3.5))


func _get_way_of_head() -> Vector2:
	var head: Node2D = character.get_bone(&"head")
	return (head.to_global(Vector2.RIGHT) - head.global_position).normalized()


func _get_claws() -> Vector2:
	var near: Vector2 = character.get_bone(&"hand_near").global_position
	return near.lerp(character.get_bone(&"foot_near").global_position, 0.4)


func _raise_dust(count: int) -> void:
	for index: int in count * 2:
		var dust: FinisherEffects.Thing = FinisherEffects.Thing.new()
		dust.picture = "dust"
		var side: float = 1.0 if index % 2 == 0 else -1.0
		dust.place = global_position + Vector2(side * randf_range(8.0, 40.0), -5.0)
		dust.speed = Vector2(side * randf_range(60.0, 170.0), randf_range(-50.0, -10.0))
		dust.drag = 3.0
		dust.sizes = Vector2(26.0, 60.0)
		dust.life = randf_range(0.4, 0.65)
		dust.angle = randf() * TAU
		effects.add_thing(dust)


## Bends the body toward what it is doing now.
func _strike_pose(delta: float) -> void:
	var fast: float = clampf(velocity.x * _faces / FLIES, -0.6, 1.4)
	var climb: float = clampf(-velocity.y / FLIES, -1.0, 1.3)
	var look: float = _pose.look
	_pose.copy(DragonPosture.new())
	_pose.look = look
	# The harder it has to work, the harder it beats its wings. On the way down it glides.
	_pose.beat = clampf(0.72 + climb * 0.9 - maxf(fast - 0.5, 0.0) * 0.5, 0.0, 1.0)
	_pose.pace = 1.25 + maxf(climb, 0.0) * 0.55
	_pose.stretch = 0.35 * maxf(fast, 0.0)
	_pose.pitch = clampf(0.16 * fast - climb * 0.3, -0.5, 0.45)
	var is_quick: bool = false
	match state:
		State.COMES:
			_pose.flare = 0.3
			_pose.jaw = 0.25
		State.ROARS:
			is_quick = _pose_roar(_age / ROARS_FOR)
		State.KINDLES:
			var share: float = smoothstep(0.0, 0.5, _age / lerpf(KINDLES_FOR.x, KINDLES_FOR.y, wits))
			_pose.coil = 1.15 * share
			_pose.pitch = -0.38 * share
			_pose.jaw = 0.3 * share
			_pose.tremble = 0.35 * share
			_pose.flare = 0.6
			_pose.beat = 0.75
			_pose.pace = 1.6
		State.BREATHES:
			is_quick = _age < 0.25
			_pose.stretch = 1.05
			_pose.jaw = 1.0
			_pose.pitch = 0.12
			_pose.tremble = 0.4
			_pose.beat = 1.0
			_pose.pace = 1.9
		State.AIMS:
			# It hangs in the air with its wings up before it drops.
			_pose.coil = 0.9
			_pose.jaw = 0.8
			_pose.tremble = 0.3
			_pose.pitch = -0.5
			_pose.flare = 1.1
			_pose.beat = clampf(0.9 - _age * 3.0, 0.0, 1.0)
			_pose.reach = 0.3
		State.SWOOPS:
			is_quick = true
			_pose_swoop(_age / _swoop_time)
		State.LANDS:
			var near: float = 1.0 - clampf(global_position.distance_to(_goal) / BRAKES_AT, 0.0, 1.0)
			_pose.reach = 0.45 * near
			_pose.pitch = lerpf(_pose.pitch, -0.55, near)
			_pose.flare = near
			_pose.beat = lerpf(_pose.beat, 0.8, near)
			_pose.pace = lerpf(_pose.pace, 1.9, near)
			_pose.coil = 0.4 * near
			_pose.planted = 1.0 - clampf(global_position.distance_to(_goal) / STANDS_FROM, 0.0, 1.0)
		State.RESTS:
			_pose_on_ground()
			_pose.stretch = 0.5
			_pose.jaw = 0.32 + 0.28 * sin(_age * 7.5)
			_pose.look = 0.35
			_pose.crouch = 0.22
		State.SNAPS:
			_pose_on_ground()
			_pose.perch = 0.75
			_pose.coil = 1.1
			_pose.lunge = -0.7
			_pose.crouch = 0.45
			_pose.jaw = 0.75
			_pose.look = 0.1
			_pose.tremble = 0.25
		State.BITES:
			is_quick = true
			_pose_on_ground()
			_pose.perch = 0.6
			_pose.stretch = 1.35
			_pose.lunge = 1.0
			_pose.pitch = 0.1
			_pose.jaw = 0.95 if _age < BITES_FOR * SHUTS_AT else 0.0
			_pose.look = 0.25
		State.RISES:
			if _age < CROUCHES_FOR:
				_pose_on_ground()
				_pose.perch = 0.0
				_pose.flare = 1.1
				_pose.crouch = 1.0
				_pose.coil = 0.5
				_pose.look = -0.2
			else:
				is_quick = true
				_pose.beat = 1.0
				_pose.pace = 2.1
				_pose.pitch = -0.4
				_pose.stretch = 0.6
		State.DIES:
			_pose_death()
	_posture.follow(_pose, delta, POSES_QUICKLY if is_quick else POSES, SWINGS)


func _pose_on_ground() -> void:
	_pose.beat = 0.0
	_pose.perch = 1.0
	_pose.pitch = 0.0
	_pose.planted = 1.0
	_pose.pace = 0.6


## It draws back, throws its head and wings up, and shakes with the roar. Returns whether that goes quickly.
func _pose_roar(share: float) -> bool:
	_pose.flare = 1.0
	_pose.beat = 0.35
	_pose.pace = 1.2
	if share < 0.28:
		_pose.coil = 1.1
		_pose.pitch = 0.18
		_pose.look = 0.45
		_pose.beat = 0.9
		return false
	if share < 0.86:
		_pose.stretch = 0.55
		_pose.coil = -0.35
		_pose.pitch = -0.5
		_pose.look = -0.5
		_pose.jaw = 1.0
		_pose.tremble = 1.0
		return share < 0.5
	_pose.jaw = 0.25
	return false


## It falls with its wings drawn in, opens them over its prey with its claws first, and beats its way up again.
func _pose_swoop(share: float) -> void:
	var along: float = atan2(velocity.y, maxf(absf(velocity.x), 1.0))
	_pose.look = 0.25
	if share < 0.34:
		_pose.fold = 0.95
		_pose.beat = 0.0
		_pose.stretch = 1.1
		_pose.pitch = clampf(along * 0.8, 0.0, 0.8)
		_pose.jaw = 0.3
	elif share < 0.62:
		_pose.flare = 1.1
		_pose.beat = 0.0
		_pose.reach = 1.0
		_pose.pitch = -0.32
		_pose.coil = 0.35
		_pose.jaw = 1.0
	else:
		_pose.beat = 1.0
		_pose.pace = 2.0
		_pose.reach = 0.25
		_pose.stretch = 0.6
		_pose.pitch = clampf(along * 0.7, -0.6, 0.0)


## The air tears its wings up as it falls. On the ground everything goes limp.
func _pose_death() -> void:
	_pose.beat = 0.0
	_pose.jaw = 0.5
	if is_on_floor() or _has_hit_ground:
		_pose.limp = 1.0
		_pose.pitch = 0.0
	else:
		_pose.flare = 1.15
		_pose.pitch = clampf(_age * 1.1, 0.0, 0.75)
		_pose.coil = -0.5
		_pose.stretch = -0.3
		_pose.look = 0.6
