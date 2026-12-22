class_name AttackSet
extends Resource
## How one kind of weapon thrusts, strikes from above and from below, and how its guard is
## held when it blocks low.

@export var thrust: ActionClip
@export var overhead: ActionClip
@export var underhand: ActionClip
@export var low_guard: ActionClip
## How much longer than usual it takes to get this weapon going and back, see
## [member AttackBook.start_times].
@export_range(0.5, 2.0, 0.05) var heft: float = 1.0
