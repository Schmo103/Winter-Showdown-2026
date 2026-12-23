class_name Buff
extends RefCounted
## Something a player can pick after a wave. It stays for the rest of the run.

enum Id {
	EDGE, HEAVY, POINT, BOOT, RAGE, HEALTH, ARMOR, LIMBS, LEECH, TROPHY, RISE, LUNGS, LIGHT, SWIFT,
	PARRY, WALL
}

var id: Id
var title: String
var text: String
## How many times the same player can take it.
var most: int


func _init(buff_id: Id, buff_title: String, buff_text: String, most_times: int) -> void:
	id = buff_id
	title = buff_title
	text = buff_text
	most = most_times


## Every buff there is. A new one goes here and into [method apply_to].
static func all() -> Array[Buff]:
	return [
		Buff.new(Id.EDGE, "Keen edge", "All your blows do 15% more damage", 6),
		Buff.new(
			Id.HEAVY, "Heavy hands",
			"Overheads and underhands do 35% more damage and throw further", 3
		),
		Buff.new(Id.POINT, "Needle point", "Thrusts do 30% more damage", 3),
		Buff.new(Id.BOOT, "Iron boot", "Kicks do three times the damage and shove much harder", 2),
		Buff.new(Id.RAGE, "Cornered", "Below a third of your health you do 60% more damage", 2),
		Buff.new(Id.HEALTH, "Thick blood", "30 more health", 6),
		Buff.new(Id.ARMOR, "Tempered plates", "Your armor takes 50% more before it breaks", 3),
		Buff.new(
			Id.LIMBS, "Tough as roots",
			"Limbs are twice as hard to cut off, and you bleed half as much", 2
		),
		Buff.new(Id.LEECH, "Blood drinker", "You heal by 12% of the damage you do", 3),
		Buff.new(Id.TROPHY, "Trophy hunter", "Every enemy you kill gives you 10 health", 3),
		Buff.new(
			Id.RISE, "Second life",
			"Once per wave you get up again by yourself, with half your health", 2
		),
		Buff.new(Id.LUNGS, "Deep lungs", "30 more stamina, and it comes back 15% faster", 4),
		Buff.new(Id.LIGHT, "Light feet", "Rolls, dashes and slides cost 35% less stamina", 2),
		Buff.new(Id.SWIFT, "Swift", "You walk and run 10% faster", 3),
		Buff.new(Id.PARRY, "Quick wrists", "You have 40% more time to parry", 2),
		Buff.new(
			Id.WALL, "Steady guard",
			"Blocks cost a third less stamina, and every parry fills it up", 2
		),
	]


func apply_to(build: PlayerBuild) -> void:
	match id:
		Id.EDGE:
			build.damage += 0.15
		Id.HEAVY:
			build.kinds *= Vector4(1.0, 1.35, 1.35, 1.0)
			build.rules.kind_push *= Vector4(1.0, 1.25, 1.25, 1.0)
		Id.POINT:
			build.kinds.x *= 1.3
		Id.BOOT:
			build.kinds.w *= 3.0
			build.kick_shove *= 1.6
		Id.RAGE:
			build.rage += 0.6
		Id.HEALTH:
			build.rules.health += 30.0
		Id.ARMOR:
			build.armor += 0.5
		Id.LIMBS:
			build.toughen()
		Id.LEECH:
			build.leech += 0.12
		Id.TROPHY:
			build.health_per_kill += 10.0
		Id.RISE:
			build.lives += 1
		Id.LUNGS:
			build.stamina.most += 30.0
			build.stamina.refill *= 1.15
		Id.LIGHT:
			build.stamina.roll *= 0.65
			build.stamina.dash *= 0.65
			build.stamina.slide *= 0.65
		Id.SWIFT:
			build.movement.walk_speed *= 1.1
			build.movement.run_speed *= 1.1
		Id.PARRY:
			build.rules.parry_window *= 1.4
		Id.WALL:
			build.rules.guard_cost *= 0.65
			build.fills_on_parry = true
