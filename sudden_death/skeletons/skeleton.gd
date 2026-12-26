class_name Skeleton
extends WaveEnemy
## A skeleton of [SuddenDeath]. It gets up from the ground, and there is no blood in it.

signal rose(place: Vector2)


## Lies on the ground at [param place] and gets up.
func come_in(place: Vector2) -> void:
	super(place)
	body.rise(true)
	rose.emit(place)


func _create_rules() -> CombatRules:
	var rules: CombatRules = super()
	rules.bleeding = Vector2.ZERO
	rules.stump_bleeding = 0.0
	return rules
