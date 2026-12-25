class_name PartsPage
extends VBoxContainer
## Swaps the parts of a character: a button for each kind of part, and under them a picture of
## every kit there is of that kind.

## Emitted when the player has put on another kit.
signal changed

const KitPicture: GDScript = preload("res://addons/character_designer/editor/panels/kit_picture.gd")
const COLUMNS: int = 4
const TILE_SIZE: Vector2 = Vector2(98, 104)
const NAMES: Dictionary[StringName, String] = {
	&"hair": "Hair and helmets", &"arms": "Arms", &"waist": "Belt", &"back": "Back"
}

var _recipe: CharacterRecipe
var _definition: CharacterDefinition
var _shown_group: StringName = &"head"
## The kit buttons by the id of their kit. "" is the one that keeps what the look has.
var _tiles: Dictionary[String, Button] = {}
## What the pictures were drawn with, to draw them again only when that has changed.
var _drawn_with: Array = []

@onready var _groups: HFlowContainer = $Groups
@onready var _scroll: ScrollContainer = $Scroll
@onready var _grid: GridContainer = $Scroll/Grid


func _ready() -> void:
	_grid.columns = COLUMNS
	var choice: ButtonGroup = ButtonGroup.new()
	for group: StringName in KitShelf.get_groups():
		var button: Button = Button.new()
		button.text = NAMES.get(group, String(group).capitalize())
		button.theme_type_variation = &"SmallButton"
		TouchScreen.make_room(button)
		button.toggle_mode = true
		button.button_group = choice
		button.button_pressed = group == _shown_group
		button.pressed.connect(_show_group.bind(group))
		_groups.add_child(button)
	visibility_changed.connect(_refresh)


## Shows the choices in [param recipe], which made [param definition].
func show_recipe(recipe: CharacterRecipe, definition: CharacterDefinition) -> void:
	_recipe = recipe
	_definition = definition
	_refresh()


func _show_group(group: StringName) -> void:
	_shown_group = group
	_scroll.scroll_vertical = 0
	_refresh()


func _refresh() -> void:
	if _recipe == null or not is_visible_in_tree():
		return
	var drawn_with: Array = [_shown_group, _recipe.look, _definition.palette.colors]
	if drawn_with != _drawn_with:
		_drawn_with = drawn_with.duplicate(true)
		_make_tiles()
	var chosen: String = _recipe.kits.get(_shown_group, "")
	for id: String in _tiles:
		_tiles[id].set_pressed_no_signal(id == chosen)


func _make_tiles() -> void:
	var focused: Variant = _tiles.find_key(get_viewport().gui_get_focus_owner())
	for tile: Button in _tiles.values():
		_grid.remove_child(tile)
		tile.queue_free()
	_tiles.clear()
	var choice: ButtonGroup = ButtonGroup.new()
	_add_tile("", "As it was", choice)
	_tiles[""].tooltip_text = "Keep what the character you started from has."
	var kits: Dictionary[String, PartKit] = KitShelf.get_kits(_shown_group)
	for id: String in kits:
		var kit: PartKit = kits[id]
		_add_tile(id, kit.display_name if kit.display_name != "" else id.capitalize(), choice)
		if not kit.parts.is_empty():
			_add_picture(_tiles[id], kit)
	if focused != null and _tiles.has(focused):
		_tiles[focused].grab_focus()


func _add_tile(id: String, text: String, choice: ButtonGroup) -> void:
	var tile: Button = Button.new()
	tile.text = text
	tile.theme_type_variation = &"TileButton"
	tile.toggle_mode = true
	tile.button_group = choice
	tile.custom_minimum_size = TILE_SIZE
	tile.clip_text = true
	tile.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tile.add_theme_font_size_override("font_size", 14)
	tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tile.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	tile.pressed.connect(_put_on.bind(id))
	_grid.add_child(tile)
	_tiles[id] = tile


func _add_picture(tile: Button, kit: PartKit) -> void:
	var picture: SubViewport = KitPicture.new()
	picture.kit = kit
	picture.wearer = _definition
	tile.add_child(picture)
	tile.icon = picture.get_texture()


func _put_on(id: String) -> void:
	if id == "":
		_recipe.kits.erase(_shown_group)
	else:
		_recipe.kits[_shown_group] = id
	changed.emit()
