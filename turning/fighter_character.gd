@tool
class_name FighterCharacter
extends ProceduralCharacter2D
## The addon's character with what this game adds to its motion: a [TurnLayer].

## Smooths turning around. Empty turns the drawing around at once.
@export var turn_layer: TurnLayer = TurnLayer.new()


func _rebuild() -> void:
	super()
	if _rig_root == null or _action_layer == null or turn_layer == null:
		return
	# Added to this character only, not to its saved motion.
	_own_and_shared_layers.insert(_own_and_shared_layers.find(_action_layer) + 1, turn_layer)
