class_name FightingStaminaRules
extends StaminaRules
## Stamina costs for the three attacks: an overhead costs as much as a heavy attack, a slash and
## a thrust as much as any other.

@export var attacks: AttackBook


func _is_heavy(clip: ActionClip, _definition: CharacterDefinition) -> bool:
	return attacks.kind_of(clip) == AttackBook.Kind.OVERHEAD
