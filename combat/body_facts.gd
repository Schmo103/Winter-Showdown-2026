class_name BodyFacts
extends RefCounted
## How tough and how fast a character is before anything happens to it, worked out the same way as in a
## fight.

## 1 for an average body, see [BodySize].
var size: float = 1.0
## What that is called.
var size_name: String = ""
var health: float = 0.0
## Its armor, as a share of a whole suit of steel.
var armor: float = 0.0
## How much the armor of each [BodyZone] takes, 0 where there is none.
var zones: PackedFloat32Array = []
## How fast it moves, as a share of an average body without armor.
var speed: float = 1.0
var has_shield: bool = false


## Reads [param character], which has to be in the tree, since what is armor is only known once it is built.
static func read(character: DamageableCharacter) -> BodyFacts:
	var facts: BodyFacts = BodyFacts.new()
	facts.size = character.body_size
	facts.size_name = _name_size(facts.size, character.rules)
	facts.zones = character.armor_strengths.duplicate()
	for weight: float in character.armor_weights:
		facts.armor += weight
	facts.health = character.rules.health_for(facts.size)
	facts.speed = 1.0 - character.rules.burden_for(facts.size, facts.armor)
	facts.has_shield = character.has_shield()
	return facts


static func _name_size(of: float, rules: CombatRules) -> String:
	if rules.is_huge(of):
		return "Huge"
	if of > rules.size_borders.y:
		return "Large"
	return "Small" if of < rules.size_borders.x else "Medium"
