class_name WavePlan
extends RefCounted
## Who comes in one wave: which enemies, how many of them at once, and how many of those go for the
## same player at a time. Every number of the difficulty is here and in [EnemyKind].

## Every so many waves a boss comes along.
const BOSS_EVERY: int = 5
const FIRST_SOLDIERS: int = 3
const FIRST_BRUTES: int = 4
## Most enemies on the map at once, whatever the wave. Every fighter costs time to animate.
const MOST_AT_ONCE: int = 5
## What each wave adds to the health and the damage of all enemies, up to the last rate.
const HEALTH_PER_WAVE: float = 0.06
const DAMAGE_PER_WAVE: float = 0.035
const STRONGEST: float = 2.5
## Health that every player after the first one adds to a boss, as a share.
const BOSS_HEALTH_PER_PLAYER: float = 0.6
## The same for all enemies, because there can't be more of them at once for four players.
const HEALTH_PER_PLAYER: float = 0.12

var wave: int = 1
## Everyone who comes, in order.
var enemies: Array[EnemyKind] = []
var at_once: int = 2
## How many go for the same player at a time. The others keep their distance until it is their turn.
var attackers: int = 1
## Time between two enemies that come in.
var pause: float = 1.6


static func create(for_wave: int, players: int) -> WavePlan:
	var plan: WavePlan = WavePlan.new()
	plan.wave = for_wave
	plan.at_once = mini(1 + ceili(for_wave / 2.0) + (players - 1), mini(2 + players, MOST_AT_ONCE))
	plan.attackers = 1 if for_wave < 4 else 2
	plan.pause = maxf(1.8 - for_wave * 0.1, 0.8)
	var count: int = roundi((1.5 + for_wave * 0.9) * (0.55 + 0.45 * players))
	if for_wave % BOSS_EVERY == 0:
		var boss: EnemyKind = EnemyKind.boss()
		boss.health *= 1.0 + BOSS_HEALTH_PER_PLAYER * (players - 1)
		plan.enemies.append(boss)
		count = ceili(count * 0.5)
	for index: int in count:
		plan.enemies.append(_pick(for_wave))
	var rate: float = for_wave - 1
	for kind: EnemyKind in plan.enemies:
		kind.strengthen(
			minf(1.0 + rate * HEALTH_PER_WAVE, STRONGEST) * (1.0 + HEALTH_PER_PLAYER * (players - 1)),
			minf(1.0 + rate * DAMAGE_PER_WAVE, STRONGEST)
		)
	return plan


static func _pick(for_wave: int) -> EnemyKind:
	var luck: float = randf()
	if for_wave >= FIRST_BRUTES and luck < minf(0.08 * (for_wave - 2), 0.35):
		return EnemyKind.brute()
	if for_wave >= FIRST_SOLDIERS and luck < minf(0.18 * (for_wave - 1), 0.85):
		return EnemyKind.soldier()
	return EnemyKind.raider()


func has_boss() -> bool:
	return enemies.any(func(kind: EnemyKind) -> bool: return kind.is_boss)
