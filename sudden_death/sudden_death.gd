class_name SuddenDeath
extends Node2D
## Ends rounds that go on for too long: the red moon rises, skeletons climb out of the ground, and a dragon comes.
## They are against everyone. The longer it lasts, the more of them there are, and the better they fight.
##
## [Duel] calls [method build] once, and then [method begin], [method stand_down] and [method clear] in every
## round. See [SkeletonKind] and [Dragon] for how strong they are.

signal began

const DRAGON: PackedScene = preload("res://sudden_death/dragon/dragon.tscn")
const DRAGONS: Array[String] = ["dragon_ash", "dragon_blood"]
## How long each stage lasts.
const STAGE_TIME: float = 14.0
## When the first skeletons get up, so that everybody has seen what is going on, and when the dragon comes.
const FIRST_COME: float = 1.6
const DRAGON_COMES: float = 11.0
## How long it takes from the end of one dragon to the next one.
const NEXT_DRAGON: float = 16.0
## Seconds between two skeletons in the first stage, and what every stage takes off that.
const PAUSE: float = 3.2
const PAUSE_PER_STAGE: float = 0.35
const SHORTEST_PAUSE: float = 1.1
## From this stage on there is one more skeleton, and two can go for the same player.
const MORE_FROM: int = 2
const GANGS_UP_FROM: int = 3
const FRONT: int = 14
const DUST: int = 5
const STONES: int = 6

var is_on: bool = false

var _time: float = 0.0
var _next_in: float = 0.0
var _dragon_in: float = 0.0
var _bodies: Array[FighterBody] = []
var _dragons: Array[Dragon] = []
var _crowd: BoneCrowd = BoneCrowd.new()
var _effects: FinisherEffects = FinisherEffects.new()
var _fall_limit: float = INF


## Builds everyone who may come, for a fight of [param fighters]. It takes a moment, so do it before the fight.
func build(fighters: Array[FighterController], bodies: Array[FighterBody], fall_limit: float) -> void:
	_bodies = bodies
	_fall_limit = fall_limit
	_effects.z_index = FRONT
	add_child(_effects)
	_crowd.players = fighters
	_crowd.player_bodies = bodies
	_crowd.entrances = [fighters[0].global_position]
	add_child(_crowd)
	_crowd.build()
	_crowd.rose.connect(_break_ground)
	for look: String in DRAGONS:
		var dragon: Dragon = DRAGON.instantiate()
		dragon.look = load(SkeletonKind.LOOKS % look)
		dragon.bodies = bodies
		dragon.effects = _effects
		dragon.level = _crowd.get_level()
		add_child(dragon)
		dragon.fell.connect(func() -> void: _dragon_in = NEXT_DRAGON)
		_dragons.append(dragon)


## Lets the red moon rise.
func begin() -> void:
	is_on = true
	_time = 0.0
	_next_in = FIRST_COME
	_dragon_in = DRAGON_COMES
	_set_stage()
	var night: RedMoon = RedMoon.find(get_tree())
	if night != null:
		night.come(self)
	began.emit()


## Stops them when the round is over. It stays night until [method clear].
func stand_down() -> void:
	if not is_on:
		return
	is_on = false
	_crowd.stand_down()
	for dragon: Dragon in _dragons:
		dragon.fly_away()


## Takes everything away for the next round.
func clear() -> void:
	is_on = false
	_time = 0.0
	_crowd.clear()
	for dragon: Dragon in _dragons:
		dragon.leave()
	_effects.fade()
	var night: RedMoon = RedMoon.find(get_tree())
	if night != null:
		night.go(self)


## Returns the ones that fighters of the computer can get at now.
func get_foes() -> Array[FighterBody]:
	var foes: Array[FighterBody] = []
	for enemy: WaveEnemy in _crowd.get_enemies():
		if enemy.is_alive():
			foes.append(enemy.body)
	for dragon: Dragon in _dragons:
		if dragon.is_down_here():
			foes.append(dragon.body)
	return foes


## Returns the dragon that should be in the picture now, or null.
func get_dragon() -> Dragon:
	for dragon: Dragon in _dragons:
		if dragon.is_near:
			return dragon
	return null


func get_stage() -> int:
	return int(_time / STAGE_TIME)


func _physics_process(delta: float) -> void:
	if not _effects.is_empty():
		_effects.step(delta)
	for enemy: WaveEnemy in _crowd.get_enemies():
		if enemy.is_alive() and enemy.position.y > _fall_limit:
			enemy.body.kill()
	if not is_on:
		return
	var stage: int = get_stage()
	_time += delta
	if get_stage() != stage:
		_set_stage()
	_next_in -= delta
	if _next_in <= 0.0 and _crowd.has_room() and _crowd.call_in(SkeletonKind.pick(get_stage())):
		_next_in = maxf(PAUSE - PAUSE_PER_STAGE * get_stage(), SHORTEST_PAUSE)
	if not _dragons.any(func(dragon: Dragon) -> bool: return dragon.state != Dragon.State.AWAY):
		_dragon_in -= delta
		if _dragon_in <= 0.0:
			_send_dragon()


func _set_stage() -> void:
	var stage: int = get_stage()
	# Four fighters are a crowd already.
	var at_once: int = 2 if _bodies.size() > 2 or stage < MORE_FROM else 3
	_crowd.begin(at_once, 2 if stage >= GANGS_UP_FROM else 1)
	for dragon: Dragon in _dragons:
		if not dragon.is_alive():
			dragon.train(stage, _bodies.size())
		else:
			dragon.sharpen(stage)


func _send_dragon() -> void:
	_dragon_in = NEXT_DRAGON
	var dragon: Dragon = _dragons.pop_front()
	_dragons.append(dragon)
	dragon.come()


## Earth and stones fly where a skeleton comes out of the ground at [param place].
func _break_ground(place: Vector2) -> void:
	for index: int in DUST:
		var dust: FinisherEffects.Thing = FinisherEffects.Thing.new()
		dust.picture = "dust"
		dust.place = place + Vector2(lerpf(-34.0, 34.0, index / (DUST - 1.0)), -4.0)
		dust.speed = Vector2(randf_range(-45.0, 45.0), randf_range(-60.0, -15.0))
		dust.drag = 2.0
		dust.sizes = Vector2(22.0, randf_range(42.0, 58.0))
		dust.life = randf_range(0.45, 0.75)
		dust.angle = randf() * TAU
		_effects.add_thing(dust)
	for index: int in STONES:
		var stone: FinisherEffects.Thing = FinisherEffects.Thing.new()
		stone.picture = "chip"
		stone.frame = index
		stone.place = place + Vector2(randf_range(-26.0, 26.0), -3.0)
		stone.speed = Vector2(randf_range(-120.0, 120.0), randf_range(-280.0, -130.0))
		stone.gravity = 900.0
		stone.turning = randf_range(-9.0, 9.0)
		stone.floor_at = place.y
		stone.sizes = Vector2.ONE * randf_range(0.5, 1.0)
		stone.life = randf_range(0.7, 1.1)
		stone.fades = 0.25
		_effects.add_thing(stone)
