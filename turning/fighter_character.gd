@tool
class_name FighterCharacter
extends ProceduralCharacter2D
## The addon's character with what this game adds to its motion: a [TurnLayer].

## Smooths turning around. Empty turns the drawing around at once.
@export var turn_layer: TurnLayer = TurnLayer.new()


func animate(delta: float) -> void:
	_keep_feet_under_slide(delta)
	super(delta)


## A slide goes further than it was drawn. Its feet are placed on the ground along the way it was
## drawn with, so what is added to that is left out.
func _keep_feet_under_slide(delta: float) -> void:
	var player: ActionPlayer = _context.action
	if player.clip == null or player.clip.id != FighterController.SLIDE_CLIP or player.is_leaving():
		return
	var speed: float = _context.input.velocity.x * _context.clip_side / absf(global_scale.x)
	var extra: float = speed - player.velocity.x
	if player.velocity.x != 0.0 or player.is_moving_character():
		player.moved.x -= extra * delta * 100.0 / _context.leg_length


func _rebuild() -> void:
	super()
	if _rig_root == null or _action_layer == null or turn_layer == null:
		return
	# Added to this character only, not to its saved motion.
	_own_and_shared_layers.insert(_own_and_shared_layers.find(_action_layer) + 1, turn_layer)
