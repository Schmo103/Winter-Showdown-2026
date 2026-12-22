class_name StaminaBar
extends ProgressBar
## A plain bar with the stamina of [member fighter], for testing.

const TINT: Color = Color(0.45, 1.0, 0.5)
const TIRED_TINT: Color = Color(1.0, 0.45, 0.4)

@export var fighter: FighterController

@onready var _label: Label = $Label


func _process(_delta: float) -> void:
	visible = fighter != null and fighter.stamina != null
	if not visible:
		return
	max_value = fighter.stamina_rules.most
	value = fighter.stamina.amount
	var is_tired: bool = fighter.stamina.is_out_of_breath
	self_modulate = TIRED_TINT if is_tired else TINT
	_label.text = "Stamina %d / %d" % [roundi(value), roundi(max_value)]
	if is_tired:
		_label.text += "    out of breath"
