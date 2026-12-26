class_name BoneCrowd
extends Crowd
## The skeletons of [SuddenDeath]. Unlike a wave of [Survival] they keep coming, wherever there is ground near
## the players.

signal rose(place: Vector2)

const SKELETON: PackedScene = preload("res://sudden_death/skeletons/skeleton.tscn")
## Every look is there once, or twice for those who come most, so nobody has to dress up in a fight.
const BUILT: Array[String] = [
	"risen_sword", "risen_axe", "guard_mace", "guard_spear", "king_greatsword", "king_scythe", "risen_sword",
]
## How far from a player they get up, and how near they may be to anyone, in pixels.
const RISES_AT: Vector2 = Vector2(110.0, 250.0)
const LEAST_ROOM: float = 85.0
const TRIES: int = 10


## Builds all of them, off the map.
func build() -> void:
	_plan = WavePlan.new()
	for look: String in BUILT:
		var skeleton: Skeleton = SKELETON.instantiate()
		skeleton.name = "Skeleton%d" % (_enemies.size() + 1)
		skeleton.position = entrances[0]
		var kind: EnemyKind = SkeletonKind.king() if look in SkeletonKind.KINGS else SkeletonKind.risen()
		var path: String = SkeletonKind.LOOKS % look
		kind.looks = [path]
		skeleton._look = path
		var drawn: CharacterDefinition = load(path)
		_looks.append(drawn)
		(skeleton.get_node(^"Character") as CrowdCharacter).definition = drawn
		_add(skeleton, kind)
		skeleton.rose.connect(rose.emit)


## Lets up to [param at_once] of them be there at a time, [param attackers] of whom go for the same player.
func begin(at_once: int, attackers: int) -> void:
	_plan.at_once = at_once
	_plan.attackers = attackers
	_plan.pause = 0.0
	_is_fighting = true


## Sends in one of [param kind]. Returns false if all who look like that are on the map already, dead or alive.
func call_in(kind: EnemyKind) -> bool:
	kind.looks = kind.looks.filter(
		func(look: String) -> bool:
			return _enemies.any(func(enemy: WaveEnemy) -> bool: return not enemy.is_out and enemy._look == look)
	)
	if kind.looks.is_empty():
		return false
	_waiting.append(kind)
	return true


func has_room() -> bool:
	return count_left() < mini(_plan.at_once, _at_most)


## Takes all of them off the map.
func clear() -> void:
	_is_fighting = false
	_waiting.clear()
	for enemy: WaveEnemy in _enemies:
		if enemy.is_out:
			enemy.leave()


func stand_down() -> void:
	_waiting.clear()
	super()


## Returns how the level can be walked, see [LevelMap].
func get_level() -> LevelMap:
	return _enemies[0].footwork.level


## They come out of the ground near a player, on the floor that player is on.
func _pick_entrance() -> Vector2:
	var best: Vector2 = entrances[0]
	var most: float = 0.0
	for attempt: int in TRIES:
		var index: int = randi() % players.size()
		if player_bodies[index].is_dead():
			continue
		var place: Vector2 = players[index].global_position
		var ground: LevelMap.Floor = get_level().floor_below(place)
		if ground == null:
			continue
		place.x += randf_range(RISES_AT.x, RISES_AT.y) * (1.0 if randf() < 0.5 else -1.0)
		place.x = ground.nearest_x(place.x)
		place.y = ground.height_at(place.x)
		var room: float = _distance_to_players(place)
		if room >= LEAST_ROOM:
			return place
		if room > most:
			most = room
			best = place
	return best
