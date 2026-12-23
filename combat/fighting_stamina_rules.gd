class_name FightingStaminaRules
extends StaminaRules
## Stamina costs for the ways to strike: an overhead and an underhand cost as much as a heavy attack, a
## thrust as much as any other, and heavy weapons cost more, see [member AttackSet.tiring].

@export var attacks: AttackBook


func cost_of(clip: ActionClip, definition: CharacterDefinition) -> float:
	var cost: float = super(clip, definition)
	if clip.kind != ActionClip.Kind.ATTACK or definition == null:
		return cost
	var known: AttackSet = attacks.find_set(definition)
	if known == null or attacks.kind_of(clip) == AttackBook.Kind.KICK:
		return cost
	return cost * known.tiring


func _is_heavy(clip: ActionClip, _definition: CharacterDefinition) -> bool:
	return AttackBook.is_heavy(attacks.kind_of(clip))
