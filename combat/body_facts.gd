class_name BodyFacts
extends RefCounted
## How tough and how fast a character is before anything happens to it, worked out the same way as in a
## fight.

## Sizes from here on down are small, and from the second one up large.
const SMALL_BELOW: float = 0.94
const LARGE_ABOVE: float = 1.06

## 1 for an average body, see [BodySize].
var size: float = 1.0
var health: float = 0.0
## Its armor, as a share of a whole suit of steel.
var armor: float = 0.0
## How fast it moves, as a share of an average body without armor.
var speed: float = 1.0
var has_shield: bool = false


## Reads [param character], which has to be in the tree, since what is armor is only known once it is built.
static func read(character: DamageableCharacter) -> BodyFacts:
	var facts: BodyFacts = BodyFacts.new()
	facts.size = character.body_size
	for weight: float in character.armor_weights:
		facts.armor += weight
	facts.health = character.rules.health_for(facts.size)
	facts.speed = 1.0 - character.rules.burden_for(facts.size, facts.armor)
	facts.has_shield = character.has_shield()
	return facts


## Returns its size in a word, and whether it has a shield.
func describe() -> String:
	var word: String = "Medium"
	if size < SMALL_BELOW:
		word = "Small"
	elif size > LARGE_ABOVE:
		word = "Large"
	return word + (", shield" if has_shield else "")
