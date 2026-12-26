class_name EnemyKind
extends RefCounted
## One kind of enemy: how it looks, and how strong, quick and clever it is.

var label: String = ""
## Characters it can look like, by their file name, or by their whole path if they are not among the characters. Those with little cloth cost the least time.
var looks: Array[String] = []
var health: float = 50.0
## Share of the damage a player does with the same weapon.
var damage: float = 0.6
## Share of the speed of a player.
var speed: float = 1.0
var size: float = 1.0
## How many times harder it is to cut something off.
var toughness: float = 1.0
## See [FighterBrain] for these.
var skill: float = 0.4
var reaction_time: float = 0.25
var attack_pause: Vector2 = Vector2(0.9, 1.9)
## How often it answers a blow at all, and gets around with rolls and jumps.
var answers: float = 0.5
var mobility: float = 0.3
var is_boss: bool = false


static func all() -> Array[EnemyKind]:
	return [raider(), soldier(), brute(), boss()]


static func path_of(look: String) -> String:
	return look if look.begins_with("res://") else "res://characters/%s.tres" % look


static func raider() -> EnemyKind:
	var kind: EnemyKind = EnemyKind.new()
	kind.label = "Raider"
	kind.looks = ["wolf_raider", "horned_exile", "huntress"]
	kind.health = 40.0
	kind.damage = 0.5
	kind.speed = 0.85
	kind.toughness = 0.7
	kind.skill = 0.25
	kind.reaction_time = 0.32
	kind.attack_pause = Vector2(1.0, 2.2)
	kind.answers = 0.35
	kind.mobility = 0.15
	return kind


static func soldier() -> EnemyKind:
	var kind: EnemyKind = EnemyKind.new()
	kind.label = "Soldier"
	kind.looks = ["shieldmaiden", "ash_drake", "storm_dancer"]
	kind.health = 65.0
	kind.damage = 0.65
	kind.speed = 0.95
	kind.skill = 0.5
	kind.reaction_time = 0.2
	kind.attack_pause = Vector2(0.7, 1.6)
	kind.answers = 0.65
	kind.mobility = 0.4
	return kind


static func brute() -> EnemyKind:
	var kind: EnemyKind = EnemyKind.new()
	kind.label = "Brute"
	kind.looks = ["orc_warlord", "stonebound", "lantern_keeper"]
	kind.health = 120.0
	kind.damage = 0.85
	kind.speed = 0.75
	kind.size = 1.12
	kind.toughness = 2.0
	kind.skill = 0.55
	kind.reaction_time = 0.22
	kind.attack_pause = Vector2(0.9, 1.8)
	kind.answers = 0.45
	kind.mobility = 0.1
	return kind


static func boss() -> EnemyKind:
	var kind: EnemyKind = EnemyKind.new()
	kind.label = "Warlord"
	kind.looks = ["grave_knight", "bell_warden", "hollow_reaper", "raven_oracle"]
	kind.health = 260.0
	kind.damage = 1.0
	kind.speed = 0.9
	kind.size = 1.3
	kind.toughness = 6.0
	kind.skill = 0.8
	kind.reaction_time = 0.14
	kind.attack_pause = Vector2(0.5, 1.2)
	kind.answers = 0.75
	kind.mobility = 0.35
	kind.is_boss = true
	return kind


## Makes this kind tougher for a later wave.
func strengthen(health_rate: float, damage_rate: float) -> void:
	health *= health_rate
	damage *= damage_rate
