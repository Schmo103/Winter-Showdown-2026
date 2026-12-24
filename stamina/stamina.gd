class_name Stamina
extends RefCounted
## The stamina of one fighter. [FighterController] steps it once per physics tick.
##
## Everything it remembers is in the four variables below, so a rollback can store and put them
## back.

var amount: float
## Seconds until it starts to come back.
var wait: float = 0.0
## True from running out until there is enough for a breath again.
var is_out_of_breath: bool = false
## From 1, fresh, to 0, tired. Follows [member is_out_of_breath] smoothly, for speeds.
var vigor: float = 1.0


func _init(rules: StaminaRules) -> void:
	amount = rules.most


## Takes [param cost] at once. A move may cost more than is left, which uses up the rest.
func pay(cost: float, rules: StaminaRules) -> void:
	if cost <= 0.0:
		return
	amount = maxf(amount - cost, 0.0)
	wait = rules.refill_delay
	is_out_of_breath = is_out_of_breath or amount <= 0.0


## Gives back [param gain]. It does not end being out of breath by itself.
func regain(gain: float, rules: StaminaRules) -> void:
	amount = minf(amount + gain, rules.most)


## Goes on by [param delta] seconds in which [param drain] was used per second.
func step(delta: float, drain: float, rules: StaminaRules) -> void:
	if drain > 0.0:
		pay(drain * delta, rules)
	elif wait > 0.0:
		wait -= delta
	else:
		amount = minf(amount + rules.refill * delta, rules.most)
	if amount >= minf(rules.breath, rules.most):
		is_out_of_breath = false
	var goal: float = 0.0 if is_out_of_breath else 1.0
	vigor = move_toward(vigor, goal, delta / maxf(rules.ease_time, 0.001))


func fill(rules: StaminaRules) -> void:
	amount = rules.most
	wait = 0.0
	is_out_of_breath = false
