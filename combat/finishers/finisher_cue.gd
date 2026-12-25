class_name FinisherCue
extends Resource
## One thing that happens in a [Finisher]. What each act does and which settings it knows is written at the
## methods of [FinisherPlay] and in combat/README.md.

@export_range(0.0, 10.0, 0.001, "suffix:s") var time: float = 0.0
@export var act: StringName = &""
@export var settings: Dictionary = {}
