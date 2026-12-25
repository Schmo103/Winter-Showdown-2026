class_name StaminaRules
extends Resource
## How much stamina a fighter has, what costs how much, and what being out of breath does.
##
## Walking, jumping, standing, crouching, hanging and climbing down are free.

## A full bar.
@export_range(1.0, 1000.0, 1.0) var most: float = 100.0

@export_group("Recovery")
## How much comes back every second.
@export_range(0.0, 500.0, 1.0, "suffix:/s") var refill: float = 45.0
## Time after using stamina until it starts to come back.
@export_range(0.0, 5.0, 0.05, "suffix:s") var refill_delay: float = 0.6
## A fighter who runs out is out of breath until this much is back.
@export_range(0.0, 1000.0, 1.0) var breath: float = 25.0

@export_group("Costs per second")
@export_range(0.0, 200.0, 1.0, "suffix:/s") var run: float = 8.0
## Climbing up a ladder or wall and pulling up onto a ledge.
@export_range(0.0, 200.0, 1.0, "suffix:/s") var climb: float = 10.0
@export_range(0.0, 200.0, 1.0, "suffix:/s") var guard: float = 8.0
## Staying up in the air with wings.
@export_range(0.0, 200.0, 1.0, "suffix:/s") var hover: float = 14.0

@export_group("Costs per move")
## Every attack but the heavy one, kicks and throws too.
@export_range(0.0, 200.0, 1.0) var attack: float = 12.0
## The heavy attack, which is also the last blow of a combo.
@export_range(0.0, 200.0, 1.0) var heavy_attack: float = 24.0
@export_range(0.0, 200.0, 1.0) var roll: float = 18.0
@export_range(0.0, 200.0, 1.0) var slide: float = 15.0
## Dashes and backsteps.
@export_range(0.0, 200.0, 1.0) var dash: float = 20.0

@export_group("Out of breath")
## Time in which the fighter slows down, and speeds up again later.
@export_range(0.0, 3.0, 0.05, "suffix:s") var ease_time: float = 0.35
## How fast a tired fighter walks, compared to a fresh one. They cannot run.
@export_range(0.1, 1.0, 0.05) var tired_walk: float = 0.8
## How fast a tired fighter climbs, compared to a fresh one. They never fall off.
@export_range(0.1, 1.0, 0.05) var tired_climb: float = 0.45


## Returns what starting [param clip] costs a fighter who looks like [param definition].
func cost_of(clip: ActionClip, definition: CharacterDefinition) -> float:
	match clip.id:
		FighterController.ROLL_CLIP:
			return roll
		FighterController.SLIDE_CLIP:
			return slide
		CombatControls.DASH_CLIP, CombatControls.BACKSTEP_CLIP:
			return dash
	if clip.kind != ActionClip.Kind.ATTACK:
		return 0.0
	return heavy_attack if _is_heavy(clip, definition) else attack


static func is_guard(clip: ActionClip) -> bool:
	return clip != null and clip.kind == ActionClip.Kind.DEFENSE


func _is_heavy(clip: ActionClip, definition: CharacterDefinition) -> bool:
	if definition == null:
		return false
	var blows: Array[ActionClip] = definition.get_weapon_actions().filter(
		func(other: ActionClip) -> bool: return other.kind == ActionClip.Kind.ATTACK
	)
	return blows.size() > 1 and blows[-1] == clip
