class_name FightingStaminaRules
extends StaminaRules
## Stamina costs for the ways to strike: an overhead costs as much as a heavy attack, the others
## as much as any other.

@export var attacks: AttackBook


func _is_heavy(clip: ActionClip, _definition: CharacterDefinition) -> bool:
	return attacks.kind_of(clip) == AttackBook.Kind.OVERHEAD
