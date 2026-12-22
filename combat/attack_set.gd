class_name AttackSet
extends Resource
## How one kind of weapon thrusts, strikes from above and from below, and how its guard is
## held when it blocks low.

@export var thrust: ActionClip
@export var overhead: ActionClip
@export var underhand: ActionClip
@export var low_guard: ActionClip
## How much longer than drawn an overhead is raised before it comes down.
@export_range(0.0, 1.0, 0.01, "suffix:s") var overhead_windup: float = 0.0
## How many times faster than drawn the thrust and the underhand go.
@export_range(0.5, 3.0, 0.05) var thrust_rate: float = 1.0
@export_range(0.5, 3.0, 0.05) var underhand_rate: float = 1.0
