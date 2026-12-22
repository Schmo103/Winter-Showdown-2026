class_name AttackSet
extends Resource
## The slash, overhead and thrust of one kind of weapon.
##
## Each is a list. Pressing the same button again during a blow goes on to the next in its list.

@export var slash: Array[ActionClip] = []
@export var overhead: Array[ActionClip] = []
@export var thrust: Array[ActionClip] = []
## What the third attack is called. A flail cannot thrust, for example.
@export var thrust_name: String = "thrust"
## How much longer than drawn an overhead is raised before it comes down.
@export_range(0.0, 1.0, 0.01, "suffix:s") var overhead_windup: float = 0.0
