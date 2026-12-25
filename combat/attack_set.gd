class_name AttackSet
extends Resource
## How one kind of weapon is used: its three blows, its three guards, and how fast and tiring it
## is.

@export var thrust: ActionClip
@export var overhead: ActionClip
@export var underhand: ActionClip
## The blows of a fighter on the ground, for a weapon that has them. They take the place of the ones above,
## which are left for the air. The light ones go for the legs, the torso and the head.
@export var lights: Array[DrawnBlow] = []
## The heavy one for the head and the one for the legs.
@export var heavy_up: DrawnBlow
@export var heavy_down: DrawnBlow
## The buttons of the combo, first to last: 0 for a light blow, 1 for the heavy one up and 2 for the heavy
## one down.
@export var combo: PackedInt32Array = []
## Poses of a block that is held low, in the middle and high. Only the first key counts, except in
## the middle one, which is the clip that plays.
@export var low_guard: ActionClip
@export var mid_guard: ActionClip
@export var high_guard: ActionClip
## Seconds from the button to the start of the strike, for a thrust, an overhead and an underhand.
@export var start_times: Vector3 = Vector3(0.15, 0.23, 0.17)
## Seconds from the end of the strike until the next blow can start.
@export var end_times: Vector3 = Vector3(0.08, 0.13, 0.1)
## What a blow costs, compared to others.
@export_range(0.2, 3.0, 0.05) var tiring: float = 1.0
## The thrust is a flat swipe with the edge or the head, not a stab with the point. It still goes
## straight to the mouse.
@export var swipes: bool = false
## How hard that swipe hits. A very heavy head needs less than 1, or a light attack does too much.
@export_range(0.2, 1.5, 0.01) var swipe_power: float = 1.0
## How hard every blow hits, compared to what the weapon does. A slow weapon gets a little more than
## 1 and a quick one a little less.
@export_range(0.5, 1.5, 0.01) var power: float = 1.0
## Below this share of the weapon's length there is only a haft or a dull part, which does little.
## Long weapons are weak against someone who gets inside.
@export_range(0.0, 1.0, 0.01) var sharp_from: float = 0.3


## Returns the place of [param blow] in [member lights], also if it is struck with the other hand, or -1.
func find_light(blow: DrawnBlow) -> int:
	if blow == null:
		return -1
	return lights.find_custom(
		func(light: DrawnBlow) -> bool: return light.clip.id == blow.clip.id
	)
