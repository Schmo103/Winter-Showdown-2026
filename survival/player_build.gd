class_name PlayerBuild
extends RefCounted
## What the buffs of one player add up to. The player's fighter gets its own copy of every rule, so
## that a buff only changes that copy.

## Below this share of the health, [member rage] counts.
const CORNERED: float = 0.34

var rules: CombatRules
var stamina: StaminaRules
var movement: PlatformerMovement
## What all blows do more, and what each kind of blow does, compared to before.
var damage: float = 1.0
var kinds: Vector4 = Vector4.ONE
var rage: float = 0.0
## How much harder a kick pushes someone away.
var kick_shove: float = 1.0
var armor: float = 1.0
## Share of the damage done that comes back as health.
var leech: float = 0.0
var health_per_kill: float = 0.0
## How often the player gets up again in one wave.
var lives: int = 0
var lives_left: int = 0
var fills_on_parry: bool = false
## How often each buff was taken, by its id.
var taken: Dictionary[Buff.Id, int] = {}
var names: Array[String] = []

var _fighter: FighterController
var _body: FighterBody
var _usual_damage: Vector4
var _bare_armor: PackedFloat32Array = []


## Gives [param fighter] rules of its own. Call it before the fighter is in the tree.
func _init(fighter: FighterController) -> void:
	_fighter = fighter
	_body = fighter.get_node(^"Body")
	var character: DamageableCharacter = fighter.get_node(^"Character")
	rules = _body.rules.duplicate()
	stamina = fighter.stamina_rules.duplicate()
	movement = fighter.movement.duplicate()
	_body.rules = rules
	character.rules = rules
	fighter.stamina_rules = stamina
	fighter.movement = movement
	_usual_damage = rules.kind_damage


func take(buff: Buff) -> void:
	taken[buff.id] = taken.get(buff.id, 0) + 1
	names.append(buff.title)
	buff.apply_to(self)
	update()


func can_take(buff: Buff) -> bool:
	return taken.get(buff.id, 0) < buff.most


## Returns up to [param count] different buffs to pick from.
func offer(count: int) -> Array[Buff]:
	var open: Array[Buff] = Buff.all().filter(can_take)
	open.shuffle()
	return open.slice(0, count)


func toughen() -> void:
	var limbs: PackedFloat32Array = rules.limb_strengths.duplicate()
	for zone: int in limbs.size():
		limbs[zone] *= 2.0
	rules.limb_strengths = limbs
	rules.bleeding *= 0.5
	rules.stump_bleeding *= 0.5


## Makes the fighter whole, with what the buffs give.
func restore() -> void:
	var character: DamageableCharacter = _body.character
	if _bare_armor.is_empty():
		_bare_armor = character.armor_strengths.duplicate()
	var strengths: PackedFloat32Array = _bare_armor.duplicate()
	for zone: int in strengths.size():
		strengths[zone] *= armor
	character.armor_strengths = strengths
	_body.restore()
	_fighter.stamina.fill(stamina)
	lives_left = lives
	update()


## Works out how hard the fighter hits now.
func update() -> void:
	var rate: float = damage
	if _body.vitals != null and _body.vitals.health < _body.get_most_health() * CORNERED:
		rate += rage
	rules.kind_damage = _usual_damage * kinds * rate


func heal(amount: float) -> void:
	if amount > 0.0 and not _body.is_dead():
		_body.vitals.health = minf(_body.vitals.health + amount, _body.get_most_health())
		update()


## The fighter did [param amount] of damage.
func on_hurt_someone(amount: float) -> void:
	heal(amount * leech)


func on_killed_someone() -> void:
	heal(health_per_kill)


func on_was_hit(blow: Blow, _outcome: Vitals.Outcome, _was_blocked: bool) -> void:
	if fills_on_parry and blow.result == Blow.Result.PARRIED:
		_fighter.stamina.fill(stamina)
	update()
