@tool
class_name FighterCharacter
extends ProceduralCharacter2D
## The addon's character with what this game adds to its motion: a [TurnLayer], its own
## rolls and faster moves.

## Smooths turning around. Empty turns the drawing around at once.
@export var turn_layer: TurnLayer = TurnLayer.new()
## Played in place of the addon's roll, unless the character has its own. Empty keeps the addon's.
@export var ground_roll: ActionClip = preload("res://rolling/roll.tres")
## The same for a roll that starts in the air.
@export var air_roll: ActionClip = preload("res://rolling/air_roll.tres")
## How many times faster than drawn a move plays, by the id of its clip. Its hit comes sooner too.
@export var action_rates: Dictionary[StringName, float] = {&"kick": 1.7}


func play_action(clip: ActionClip, direction: float = 0.0) -> void:
	super(_at_own_rate(_own_roll(clip)), direction)


func animate(delta: float) -> void:
	_keep_feet_under_body(delta)
	super(delta)


func _own_roll(clip: ActionClip) -> ActionClip:
	if clip == null or clip.id != FighterController.ROLL_CLIP:
		return clip
	if definition != null and definition.find_own_action(clip.id) != null:
		return clip
	var roll: ActionClip = ground_roll if _context.input.on_floor else air_roll
	return roll if roll != null else clip


func _at_own_rate(clip: ActionClip) -> ActionClip:
	if clip == null or not action_rates.has(clip.id):
		return clip
	# A copy, because every character shares the saved clip.
	var faster: ActionClip = clip.duplicate() as ActionClip
	faster.speed *= action_rates[clip.id]
	return faster


## Slides, rolls and dashes go further than they were drawn. Their feet are placed on the ground
## along the way it was drawn with, so what is added to that is left out.
func _keep_feet_under_body(delta: float) -> void:
	var player: ActionPlayer = _context.action
	if player.clip == null or player.is_leaving() or not _context.input.on_floor:
		return
	var id: StringName = player.clip.id
	if id != FighterController.SLIDE_CLIP and not id in FighterController.DODGE_CLIPS:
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
