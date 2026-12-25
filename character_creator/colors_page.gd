class_name ColorsPage
extends ScrollContainer
## Picks the color of every material a character wears. A few colors that suit it are one press
## away, and the first square of a row opens a picker for any other.

## Emitted when the player has picked another color.
signal changed

## Colors that are not a material: ink, blood and the white of the eye.
const FIXED_SLOTS: Array[StringName] = [&"deep", &"blood", &"outline", &"eye_white"]
## Offered for materials that no color scheme has.
const ANY_COLORS: Array[Color] = [
	Color("5e1f22"),
	Color("7a5a34"),
	Color("4f5b3a"),
	Color("35505a"),
	Color("46385a"),
	Color("8b8c94"),
	Color("2e2a2c"),
]
## Materials that are offered the colors of another one.
const LIKE: Dictionary[StringName, StringName] = {
	&"beard": &"hair", &"iron": &"steel", &"brass": &"gold", &"wood": &"leather", &"fur": &"pelt"
}
const SWATCH_SIZE: Vector2 = Vector2(30, 28)

var _recipe: CharacterRecipe
var _slots: Array[StringName] = []
var _pickers: Dictionary[StringName, ColorPickerButton] = {}

@onready var _schemes: HFlowContainer = $Column/Schemes
@onready var _rows: GridContainer = $Column/Rows


func _ready() -> void:
	_add_button(_schemes, "As drawn", _forget_colors)
	for scheme: Palette in CharacterRecipe.get_schemes():
		var title: String = scheme.resource_path.get_file().get_basename().capitalize()
		_add_button(_schemes, title, _use_scheme.bind(scheme))


## Shows the choices in [param recipe], which made [param definition].
func show_recipe(recipe: CharacterRecipe, definition: CharacterDefinition) -> void:
	_recipe = recipe
	var slots: Array[StringName] = _find_slots(definition)
	if slots != _slots:
		_slots = slots
		_make_rows()
	for slot: StringName in _pickers:
		_pickers[slot].color = definition.palette.get_color(slot)


## Returns the materials that are seen on [param definition].
func _find_slots(definition: CharacterDefinition) -> Array[StringName]:
	var found: Array[StringName] = []
	for part: BodyPart in definition.parts:
		if not part is FilledPart or not part.visible:
			continue
		for slot: StringName in (part as FilledPart).get_slots():
			var base: StringName = CharacterRecipe.ColorRamp.base_of(slot)
			if (
				definition.palette.colors.has(base)
				and not FIXED_SLOTS.has(base)
				and not found.has(base)
			):
				found.append(base)
	found.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return found


func _make_rows() -> void:
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_pickers.clear()
	for slot: StringName in _slots:
		var label: Label = Label.new()
		label.text = String(slot).capitalize()
		label.custom_minimum_size.x = 84
		_rows.add_child(label)
		var row: HBoxContainer = HBoxContainer.new()
		_rows.add_child(row)
		var picker: ColorPickerButton = ColorPickerButton.new()
		picker.edit_alpha = false
		picker.custom_minimum_size = Vector2(56, SWATCH_SIZE.y)
		picker.tooltip_text = "Pick any color"
		picker.color_changed.connect(_pick.bind(slot))
		row.add_child(picker)
		_pickers[slot] = picker
		for color: Color in _suggest(slot):
			row.add_child(_make_swatch(slot, color))


func _suggest(slot: StringName) -> Array[Color]:
	var source: StringName = LIKE.get(slot, slot)
	var colors: Array[Color] = []
	colors.assign(CharacterRecipe.CharacterMixer.COLOR_CHOICES.get(source, []))
	if not colors.is_empty():
		return colors
	for scheme: Palette in CharacterRecipe.get_schemes():
		if scheme.colors.has(source):
			colors.append(scheme.colors[source])
	return colors if not colors.is_empty() else ANY_COLORS


func _make_swatch(slot: StringName, color: Color) -> Button:
	var swatch: Button = Button.new()
	swatch.custom_minimum_size = SWATCH_SIZE
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(3)
	fill.border_color = Ink.BLACK
	fill.set_border_width_all(2)
	for state: String in ["normal", "hover", "pressed"]:
		swatch.add_theme_stylebox_override(state, fill)
	swatch.pressed.connect(_pick.bind(color, slot))
	return swatch


func _add_button(parent: Control, text: String, action: Callable) -> void:
	var button: Button = Button.new()
	button.text = text
	button.theme_type_variation = &"SmallButton"
	TouchScreen.make_room(button)
	button.pressed.connect(action)
	parent.add_child(button)


func _pick(color: Color, slot: StringName) -> void:
	_recipe.colors[slot] = color
	changed.emit()


func _use_scheme(scheme: Palette) -> void:
	for slot: StringName in scheme.colors:
		_recipe.colors[slot] = scheme.colors[slot]
	changed.emit()


func _forget_colors() -> void:
	_recipe.colors.clear()
	changed.emit()
