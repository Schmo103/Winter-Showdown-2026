class_name ParryTiming
extends RefCounted
## Knows whether a block that was just raised still counts as a parry.
##
## Raising a block opens a short window. Raising it again too soon opens none, so pressing the
## button over and over does not parry. Plain numbers that change in [method press] and
## [method step] only, for a rollback.

## Seconds left in which a block parries.
var window: float = 0.0
## Seconds until raising a block can parry again.
var rest: float = 0.0


func press(rules: CombatRules) -> void:
	window = rules.parry_window if rest <= 0.0 else 0.0
	rest = rules.parry_rest


## Bringing a block that is up to another stance opens the window too, if it can.
func shift(rules: CombatRules) -> void:
	if rest <= 0.0:
		press(rules)


func step(delta: float) -> void:
	window = maxf(window - delta, 0.0)
	rest = maxf(rest - delta, 0.0)


func reset() -> void:
	window = 0.0
	rest = 0.0
