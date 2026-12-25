class_name Vitals
extends RefCounted
## The health, armor and limbs of one fighter.
##
## Everything it remembers is in the plain variables below, and it only changes in
## [method take], [method block] and [method step], so a rollback can store them and put
## them back.


## What a blow did.
class Outcome:
	extends RefCounted
	var health_lost: float = 0.0
	## Damage that armor or a shield took instead of the body.
	var stopped: float = 0.0
	var armor_broke: bool = false
	var severed: bool = false
	var died: bool = false


var health: float
## Speed at which health is being lost.
var bleeding: float = 0.0
## Damage left in the armor of each zone, 0 for none.
var armor: PackedFloat32Array = []
var shield: float = 0.0
## Cutting damage each zone has taken.
var cuts: PackedFloat32Array = []
## One bit for each zone that is lost.
var lost: int = 0


func _init(rules: CombatRules, full_armor: PackedFloat32Array, has_shield: bool, most_health: float) -> void:
	health = most_health
	armor = full_armor.duplicate()
	shield = rules.shield_strength if has_shield else 0.0
	cuts.resize(BodyZone.COUNT)


func is_dead() -> bool:
	return health <= 0.0


func has(zone: int) -> bool:
	return lost & (1 << zone) == 0


## Says that this body never had [param zone].
func leave_out(zone: int) -> void:
	lost |= 1 << zone


## Takes [param blow]. [param on_armor] says whether it landed on the armor of its zone and
## not on a gap in it.
func take(blow: Blow, on_armor: bool, rules: CombatRules) -> Outcome:
	var outcome: Outcome = Outcome.new()
	var zone: int = blow.zone
	var was_dead: bool = is_dead()
	var passed: Vector3 = Vector3(blow.cut, blow.stab, blow.blunt)
	if on_armor and armor[zone] > 0.0:
		var stopped: Vector3 = passed * rules.stops * rules.kind_stopped[blow.kind]
		var wear: float = Vector3(stopped.x, stopped.y, blow.blunt).dot(rules.wears)
		wear *= rules.kind_wear[blow.kind]
		# What breaks lets through whatever it had no strength left for.
		stopped *= minf(armor[zone] / maxf(wear, 0.001), 1.0)
		armor[zone] = maxf(armor[zone] - wear, 0.0)
		outcome.armor_broke = armor[zone] <= 0.0
		outcome.stopped = stopped.x + stopped.y + stopped.z
		passed -= stopped
	outcome.health_lost = minf(
		(passed.x + passed.y + passed.z) * rules.health_shares[zone], rules.strongest_blow
	)
	health = maxf(health - outcome.health_lost, 0.0)
	bleeding += Vector2(passed.x, passed.y).dot(rules.bleeding)
	var strength: float = rules.limb_strengths[zone]
	var is_deadly: bool = zone == BodyZone.Id.HEAD or BodyZone.is_leg(zone)
	var cut: float = passed.x + passed.y * 0.4
	if is_deadly and not is_dead():
		# It takes more than one blow to kill someone who is whole.
		cut = minf(cut, strength * 0.95)
	cuts[zone] += cut
	if is_dead():
		strength *= rules.killing_share
	if strength > 0.0 and cuts[zone] >= strength and passed.x >= rules.severing_cut:
		outcome.severed = true
		for gone: int in BodyZone.all()[zone].with_rest():
			lost |= 1 << gone
			armor[gone] = 0.0
		bleeding += rules.stump_bleeding
		if is_deadly:
			# There is no fighting on without a head, or on one leg.
			health = 0.0
	outcome.died = is_dead() and not was_dead
	return outcome


## Lets part of [param blow] through a block that is too weak for it. It hurts, but does not kill.
func take_through_block(blow: Blow, rules: CombatRules) -> float:
	var most: float = minf(rules.strongest_blow, maxf(health - 1.0, 0.0))
	var lost: float = clampf(blow.total() * rules.tired_block_damage, 0.0, most)
	health -= lost
	return lost


## Stops [param blow] with the shield, or with the weapon if there is none.
func block(blow: Blow, rules: CombatRules) -> Outcome:
	var outcome: Outcome = Outcome.new()
	outcome.stopped = blow.total()
	if shield > 0.0:
		var wear: float = Vector3(blow.cut, blow.stab, blow.blunt).dot(rules.wears)
		shield = maxf(shield - wear * rules.kind_wear[blow.kind], 0.0)
		outcome.armor_broke = shield <= 0.0
	return outcome


## Bleeds for [param delta] seconds. Returns true if that was the end.
func step(delta: float, rules: CombatRules) -> bool:
	if is_dead() or bleeding <= 0.0:
		return false
	health = maxf(health - bleeding * delta, 0.0)
	bleeding *= pow(rules.bleeding_kept, delta)
	if bleeding < 0.05:
		bleeding = 0.0
	return is_dead()
