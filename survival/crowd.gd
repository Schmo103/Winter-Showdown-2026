class_name Crowd
extends Node2D
## The enemies: it sends them in, tells each one whom to go for, and decides whose turn it is.
##
## All of them are built once and used again. How many are on the map at a time depends on the
## [WavePlan], and on whether the computer keeps up.

signal enemy_fell(enemy: WaveEnemy, killer: FighterBody)
signal enemy_was_hit(enemy: WaveEnemy, blow: Blow, outcome: Vitals.Outcome, was_blocked: bool)

const ENEMY: PackedScene = preload("res://survival/wave_enemy.tscn")
const RULES: CombatRules = preload("res://combat/combat_rules.tres")
const MOVEMENT: PlatformerMovement = preload("res://single_player_demo/demo_movement.tres")
## How often it is decided who goes for whom, in ticks.
const THINK_EVERY: int = 12
## How much nearer another player has to be before an enemy turns to them, and how much further away
## one counts for every enemy who is already after them, in pixels.
const LOYALTY: float = 120.0
const CROWDED: float = 160.0
## Whoever has their turn keeps it until someone else is this much nearer.
const KEEPS_TURN: float = 70.0
## Enemies come in at least this far away from everyone, where that is possible.
const COMES_FROM: float = 380.0
## Milliseconds that a tick takes from which time has to be saved, and below which it need not be
## any more. A tick is 16.7 long, and drawing needs some of that.
const TOO_SLOW: float = 8.5
const QUICK_AGAIN: float = 4.0
## From here on fewer of them are on the map at a time.
const FAR_TOO_SLOW: float = 14.0
const FEWEST_AT_ONCE: int = 2

## Where they come in.
var entrances: Array[Vector2] = []
var players: Array[FighterController] = []
var player_bodies: Array[FighterBody] = []

var _enemies: Array[WaveEnemy] = []
var _plan: WavePlan
## Enemies of the wave that have not come yet.
var _waiting: Array[EnemyKind] = []
var _to_dress: Array[WaveEnemy] = []
var _next_in: float = 0.0
var _is_fighting: bool = false
var _last_entrance: Vector2 = Vector2.INF
## Every look there is, so that none has to be read from the disk in a fight.
var _looks: Array[Resource] = []
var _load: WorkMeter = WorkMeter.new()
var _at_most: int = WavePlan.MOST_AT_ONCE


func _ready() -> void:
	CrowdCharacter.saves_time = false
	process_physics_priority = -20
	add_child(_load)
	_load.measured.connect(_on_measured)


func _exit_tree() -> void:
	CrowdCharacter.saves_time = false


## Builds [param count] enemies. Do it before the fight, it takes a moment.
func fill(count: int) -> void:
	for kind: EnemyKind in EnemyKind.all():
		for look: String in kind.looks:
			_looks.append(load(EnemyKind.path_of(look)))
	for index: int in count:
		var enemy: WaveEnemy = ENEMY.instantiate()
		enemy.name = "Enemy%d" % (index + 1)
		# On the map, so that the first look at the ground finds some.
		enemy.position = entrances[index % entrances.size()]
		var kind: EnemyKind = EnemyKind.raider()
		(enemy.get_node(^"Character") as CrowdCharacter).definition = load(
			EnemyKind.path_of(kind.looks[index % kind.looks.size()])
		)
		_add(enemy, kind)


## Puts [param enemy], who looks like [param kind] already, among the others and off the map.
func _add(enemy: WaveEnemy, kind: EnemyKind) -> void:
	add_child(enemy)
	(enemy.character as CrowdCharacter).rests_first = _enemies.size() % 2 == 0
	enemy.become(kind)
	# Deferred, because a body falls before it says who struck it.
	enemy.body.died.connect(_on_died.bind(enemy), CONNECT_DEFERRED)
	enemy.body.was_hit.connect(
		func(blow: Blow, outcome: Vitals.Outcome, was_blocked: bool) -> void:
			enemy_was_hit.emit(enemy, blow, outcome, was_blocked)
	)
	if _enemies.is_empty():
		enemy.footwork.find_floor(enemy.position)
	else:
		# They all move alike, so one look at the level does for all.
		enemy.footwork.level = _enemies[0].footwork.level
	_enemies.append(enemy)
	enemy.leave()


## Gets ready for [param plan]. Its enemies dress one after the other, a frame apart. None of them
## comes in before [method start], so the players have all the time they need to pick a buff.
func prepare(plan: WavePlan) -> void:
	_is_fighting = false
	_plan = plan
	_waiting = plan.enemies.duplicate()
	_to_dress.clear()
	for index: int in _enemies.size():
		var enemy: WaveEnemy = _enemies[index]
		if enemy.is_out:
			enemy.leave()
		if index < _waiting.size():
			_to_dress.append(enemy)


func start() -> void:
	while not _to_dress.is_empty():
		_dress_next()
	_is_fighting = true
	_next_in = 0.0


## Stops everyone where they are, after the players have lost.
func stand_down() -> void:
	_is_fighting = false
	for enemy: WaveEnemy in _enemies:
		if enemy.is_out:
			enemy.go_for(null)


## Returns how many enemies of the wave still have to fall.
func count_left() -> int:
	return _waiting.size() + _count_alive()


func get_enemies() -> Array[WaveEnemy]:
	return _enemies


func _process(_delta: float) -> void:
	if not _to_dress.is_empty():
		_dress_next()


func _physics_process(delta: float) -> void:
	if not _is_fighting:
		return
	_next_in -= delta
	if _next_in <= 0.0 and not _waiting.is_empty():
		if _count_alive() < mini(_plan.at_once, _at_most):
			_send_in()
	_step_apart(delta)
	if Engine.get_physics_frames() % THINK_EVERY == 0:
		_choose_targets()
		_give_turns()
		_dress_ahead()


func _dress_next() -> void:
	var enemy: WaveEnemy = _to_dress.pop_front()
	var place: int = _enemies.find(enemy)
	enemy.become(_plan.enemies[place])


## Lets one of those who are off the map dress up for what the wave still needs. If they only did that
## when they are sent in, everybody would see the game stop for a moment.
func _dress_ahead() -> void:
	var needed: Array[EnemyKind] = _waiting.duplicate()
	var idle: WaveEnemy = null
	for enemy: WaveEnemy in _enemies:
		if enemy.is_out:
			continue
		var fitting: int = needed.find_custom(
			func(wanted: EnemyKind) -> bool: return enemy.looks_like(wanted)
		)
		if fitting >= 0:
			needed.remove_at(fitting)
		else:
			idle = enemy
	if idle != null and not needed.is_empty():
		idle.become(needed[0])


func _count_alive() -> int:
	var count: int = 0
	for enemy: WaveEnemy in _enemies:
		if enemy.is_alive():
			count += 1
	return count


## Sends in one of the wave. Somebody who already looks right goes first, because dressing up takes
## a moment.
func _send_in() -> void:
	var free: Array[WaveEnemy] = _enemies.filter(
		func(enemy: WaveEnemy) -> bool: return not enemy.is_out
	)
	if free.is_empty():
		return
	var kind: EnemyKind = _waiting[0]
	var found: WaveEnemy = free[0]
	for wanted: EnemyKind in _waiting:
		var fitting: int = free.find_custom(
			func(enemy: WaveEnemy) -> bool: return enemy.looks_like(wanted)
		)
		if fitting >= 0:
			kind = wanted
			found = free[fitting]
			break
	_waiting.erase(kind)
	if found.kind != kind:
		found.become(kind)
	found.come_in(_pick_entrance())
	_next_in = _plan.pause
	_choose_targets()
	_give_turns()


func _pick_entrance() -> Vector2:
	var far: Array[Vector2] = []
	var farthest: Vector2 = entrances[0]
	for place: Vector2 in entrances:
		if _distance_to_players(place) > _distance_to_players(farthest):
			farthest = place
		if _distance_to_players(place) >= COMES_FROM and place != _last_entrance:
			far.append(place)
	_last_entrance = far.pick_random() if not far.is_empty() else farthest
	return _last_entrance


func _distance_to_players(place: Vector2) -> float:
	var nearest: float = INF
	for index: int in players.size():
		if not player_bodies[index].is_dead():
			nearest = minf(nearest, players[index].global_position.distance_to(place))
	return nearest


## Everyone goes for the nearest player, but not all for the same one.
func _choose_targets() -> void:
	var after: Dictionary[FighterController, int] = {}
	for enemy: WaveEnemy in _enemies:
		if not enemy.is_alive() or enemy.footwork.is_busy() and enemy.target != null:
			continue
		var best: FighterController = null
		var least: float = INF
		for index: int in players.size():
			var player: FighterController = players[index]
			if player_bodies[index].is_dead():
				continue
			var away: float = enemy.global_position.distance_to(player.global_position)
			away += CROWDED * after.get(player, 0)
			if player == enemy.target:
				away -= LOYALTY
			if away < least:
				least = away
				best = player
		enemy.go_for(best)
		if best != null:
			after[best] = after.get(best, 0) + 1


func _give_turns() -> void:
	for player: FighterController in players:
		var near: Array[WaveEnemy] = _enemies.filter(
			func(enemy: WaveEnemy) -> bool: return enemy.is_alive() and enemy.target == player
		)
		near.sort_custom(
			func(a: WaveEnemy, b: WaveEnemy) -> bool: return _rank(a, player) < _rank(b, player)
		)
		for index: int in near.size():
			near[index].has_turn = index < _plan.attackers


func _rank(enemy: WaveEnemy, player: FighterController) -> float:
	var away: float = enemy.global_position.distance_to(player.global_position)
	if enemy.has_turn:
		away -= KEEPS_TURN
	return away - KEEPS_TURN if enemy.kind.is_boss else away


func _step_apart(delta: float) -> void:
	for index: int in _enemies.size():
		var one: WaveEnemy = _enemies[index]
		if not one.is_alive() or one.has_turn:
			continue
		for other: WaveEnemy in _enemies:
			if other == one or not other.is_alive():
				continue
			var gap: Vector2 = one.global_position - other.global_position
			if absf(gap.x) < WaveEnemy.ELBOW_ROOM and absf(gap.y) < WaveEnemy.ELBOW_ROOM:
				var side: float = signf(gap.x)
				if side == 0.0:
					side = 1.0 if index % 2 == 0 else -1.0
				one.step_aside(side, delta)
				break


func _on_died(enemy: WaveEnemy) -> void:
	enemy_fell.emit(enemy, enemy.last_attacker)


## Saves time where it is seen least once the computer can't keep up.
func _on_measured(milliseconds: float) -> void:
	if milliseconds > TOO_SLOW:
		if CrowdCharacter.saves_time and milliseconds > FAR_TOO_SLOW:
			_at_most = maxi(_at_most - 1, maxi(FEWEST_AT_ONCE, players.size()))
		CrowdCharacter.saves_time = true
		return
	_at_most = mini(_at_most + 1, WavePlan.MOST_AT_ONCE)
	if milliseconds < QUICK_AGAIN:
		CrowdCharacter.saves_time = false
