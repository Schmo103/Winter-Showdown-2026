class_name BuildPage
extends VBoxContainer
## Changes how a character is built, with a slider for each proportion.

## Emitted when the player has moved a slider.
signal changed

const Tool: GDScript = CharacterRecipe.ProportionTool
const LABELS: Dictionary[StringName, String] = {
	Tool.HEAD: "Head size",
	Tool.TORSO: "Torso length",
	Tool.ARMS: "Arm length",
	Tool.LEGS: "Leg length",
	Tool.BUILD: "Thickness",
	Tool.SHOULDERS: "Shoulder width",
	Tool.HIPS: "Hip width",
	Tool.HANDS: "Hand size",
	Tool.FEET: "Foot length",
}

var _recipe: CharacterRecipe
var _sliders: Dictionary[StringName, HSlider] = {}
var _amounts: Dictionary[StringName, Label] = {}

@onready var _rows: GridContainer = $Rows
@onready var _reset: Button = $Reset


func _ready() -> void:
	for group: StringName in LABELS:
		_add_slider(group)
	_reset.pressed.connect(_forget_build)


## Shows the choices in [param recipe].
func show_recipe(recipe: CharacterRecipe, _definition: CharacterDefinition) -> void:
	_recipe = recipe
	for group: StringName in _sliders:
		var percent: float = recipe.build_factors.get(group, 1.0) * 100.0
		_sliders[group].set_value_no_signal(percent)
		_amounts[group].text = "%d%%" % roundi(percent)


func _add_slider(group: StringName) -> void:
	var label: Label = Label.new()
	label.text = LABELS[group]
	_rows.add_child(label)
	var slider: HSlider = HSlider.new()
	var reach: Vector2 = CharacterRecipe.BUILD_RANGES[group]
	slider.min_value = roundf(reach.x * 100.0)
	slider.max_value = roundf(reach.y * 100.0)
	slider.step = 1.0
	slider.custom_minimum_size.y = 34
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(_on_moved.bind(group))
	_rows.add_child(slider)
	_sliders[group] = slider
	var amount: Label = Label.new()
	amount.custom_minimum_size.x = 48
	_rows.add_child(amount)
	_amounts[group] = amount


func _on_moved(percent: float, group: StringName) -> void:
	_recipe.build_factors[group] = percent / 100.0
	changed.emit()


func _forget_build() -> void:
	_recipe.build_factors.clear()
	changed.emit()
