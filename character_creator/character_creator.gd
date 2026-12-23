class_name CharacterCreator
extends Control
## The screen where a player makes characters and saves them for the fights.
##
## It changes a [CharacterRecipe] and shows what that makes. [SavedCharacters] keeps the finished
## ones.

const MENU: String = "res://menu/main_menu.tscn"
const NEW_NAME: String = "Fighter %d"
## The zones whose armor is shown, by what they are called. Of a pair of limbs, the near one.
const ARMOR_ZONES: Dictionary[String, BodyZone.Id] = {
	"head": BodyZone.Id.HEAD,
	"torso": BodyZone.Id.TORSO,
	"upper arms": BodyZone.Id.NEAR_UPPER_ARM,
	"forearms": BodyZone.Id.NEAR_FOREARM,
	"thighs": BodyZone.Id.NEAR_THIGH,
	"shins": BodyZone.Id.NEAR_SHIN,
}

## Where Back leads to, or "" for the main menu. It counts once.
static var next_exit: String = ""
## The name of the character that was saved last since the screen was opened, or "".
static var last_saved: String = ""

var _recipe: CharacterRecipe
## The name the shown character is saved under, or "" if it is new.
var _saved_as: String = ""
## Whether something is not saved yet, and whether the player chose any of that by hand.
var _is_unsaved: bool = false
var _has_own_work: bool = false
## Whether the character has to be built again.
var _is_stale: bool = false
## What to do once the player has said yes.
var _after_yes: Callable
var _dice: RandomNumberGenerator = RandomNumberGenerator.new()
var _embedded_before: bool = false
var _exit: String = MENU

@onready var _name: LineEdit = %Name
@onready var _saved: VBoxContainer = %Saved
@onready var _nobody: Label = %Nobody
@onready var _looks: OptionButton = %Looks
@onready var _delete: Button = %Delete
@onready var _message: Label = %Message
@onready var _summary: Label = %Summary
@onready var _tabs: TabContainer = %Tabs
@onready var _moves: HFlowContainer = %Moves
@onready var _preview: CharacterPreview = %Preview
@onready var _question: ConfirmationDialog = %Question
@onready var _parts: PartsPage = %Parts
@onready var _colors: ColorsPage = %Colors
@onready var _build: BuildPage = %Build


func _ready() -> void:
	last_saved = ""
	if next_exit != "":
		_exit = next_exit
		next_exit = ""
		%Back.text = "Back to character select"
	# Questions and the color picker open inside the game, where a gamepad reaches them.
	_embedded_before = get_window().gui_embed_subwindows
	get_window().gui_embed_subwindows = true
	for look: String in KitShelf.get_looks():
		_looks.add_item("Plain fighter" if look == KitShelf.PLAIN_LOOK else look.capitalize())
		_looks.set_item_metadata(-1, look)
	_add_moves()
	_name.max_length = CharacterRecipe.LONGEST_NAME
	_name.text_changed.connect(func(_text: String) -> void: _is_unsaved = true)
	_name.text_submitted.connect(func(_text: String) -> void: _on_save_pressed())
	_looks.item_selected.connect(_on_look_selected)
	%New.pressed.connect(func() -> void: _ask_if(_is_unsaved, _start_new))
	%Surprise.pressed.connect(func() -> void: _ask_if(_has_own_work, _surprise))
	%Save.pressed.connect(_on_save_pressed)
	%Back.pressed.connect(_leave)
	_delete.pressed.connect(_on_delete_pressed)
	_question.confirmed.connect(func() -> void: _after_yes.call())
	for page: Control in [_parts, _colors, _build]:
		page.connect(&"changed", _on_changed)
	_start_new()
	%Surprise.grab_focus()


func _exit_tree() -> void:
	get_window().gui_embed_subwindows = _embedded_before


## Builds the character at most once per frame, however fast a slider moves.
func _process(_delta: float) -> void:
	if _is_stale:
		_is_stale = false
		_show_recipe()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		accept_event()
		_leave()
	var button: InputEventJoypadButton = event as InputEventJoypadButton
	if button == null or not button.pressed:
		return
	if button.button_index == JOY_BUTTON_RIGHT_SHOULDER:
		_turn_page(1)
	elif button.button_index == JOY_BUTTON_LEFT_SHOULDER:
		_turn_page(-1)


func _turn_page(step: int) -> void:
	_tabs.current_tab = posmod(_tabs.current_tab + step, _tabs.get_tab_count())
	_tabs.get_tab_bar().grab_focus()


func _add_moves() -> void:
	var choice: ButtonGroup = ButtonGroup.new()
	for move: CharacterPreview.Move in CharacterPreview.Move.values():
		var button: Button = Button.new()
		button.text = CharacterPreview.NAMES[move]
		button.theme_type_variation = &"SmallButton"
		button.toggle_mode = true
		button.button_group = choice
		button.button_pressed = move == CharacterPreview.Move.STAND
		button.pressed.connect(_preview.play.bind(move))
		_moves.add_child(button)


func _start_new() -> void:
	var recipe: CharacterRecipe = CharacterRecipe.new()
	recipe.look = KitShelf.FIRST_LOOK
	_edit(recipe, "")


func _surprise() -> void:
	_edit(CharacterRecipe.make_up(_dice), "")
	_is_unsaved = true


## Goes on with [param recipe], which is saved as [param saved_as] or is new if that is "".
func _edit(recipe: CharacterRecipe, saved_as: String) -> void:
	_recipe = recipe
	_saved_as = saved_as
	_name.text = saved_as if saved_as != "" else _find_free_name()
	_is_unsaved = false
	_has_own_work = false
	_message.text = ""
	_show_recipe()
	_list_saved()


func _find_free_name() -> String:
	var number: int = 1
	while SavedCharacters.has(NEW_NAME % number):
		number += 1
	return NEW_NAME % number


func _show_recipe() -> void:
	var definition: CharacterDefinition = _recipe.build()
	if definition == null:
		# The look it started from is not in the game any more.
		_message.text = "Its starting character \"%s\" is gone, so it starts from the plain one." % (
			_recipe.look
		)
		_recipe.look = KitShelf.PLAIN_LOOK
		definition = _recipe.build()
	_preview.show_character(definition)
	_parts.show_recipe(_recipe, definition)
	_colors.show_recipe(_recipe, definition)
	_build.show_recipe(_recipe, definition)
	_looks.select(KitShelf.get_looks().find(_recipe.look))
	_summary.text = _summarize(definition)


## Returns what counts in a fight: the weapon, the shield and the armor.
func _summarize(definition: CharacterDefinition) -> String:
	var weapon: String = "bare hands"
	if definition.weapon != null:
		weapon = String(WeaponShape.name_of(definition)).replace("_", " ")
	var armor: PackedStringArray = []
	for zone_name: String in ARMOR_ZONES:
		var strength: float = _preview.character.armor_strengths[ARMOR_ZONES[zone_name]]
		if strength > 0.0:
			armor.append("%s %d" % [zone_name, roundi(strength)])
	return "Fights with: %s%s\nArmor: %s" % [
		weapon,
		" and a shield" if definition.shield != null else "",
		", ".join(armor) if not armor.is_empty() else "none",
	]


func _list_saved() -> void:
	for button: Node in _saved.get_children():
		_saved.remove_child(button)
		button.queue_free()
	var names: Array[String] = SavedCharacters.list()
	for character_name: String in names:
		var button: Button = Button.new()
		button.text = character_name
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.toggle_mode = true
		button.button_pressed = character_name == _saved_as
		button.clip_text = true
		button.pressed.connect(_on_saved_pressed.bind(button))
		_saved.add_child(button)
	_nobody.visible = names.is_empty()
	_delete.disabled = _saved_as == ""


func _on_changed() -> void:
	_is_unsaved = true
	_has_own_work = true
	_is_stale = true
	_message.text = ""


func _on_saved_pressed(button: Button) -> void:
	# It only looks pressed once its character is shown.
	button.set_pressed_no_signal(button.text == _saved_as)
	_ask_if(_is_unsaved, _open.bind(button.text))


func _open(character_name: String) -> void:
	var recipe: CharacterRecipe = SavedCharacters.load_recipe(character_name)
	if recipe == null:
		_message.text = "%s could not be read." % character_name
		return
	_edit(recipe, character_name)
	for button: Button in _saved.get_children():
		if button.text == character_name:
			button.grab_focus()


func _on_look_selected(index: int) -> void:
	var look: String = _looks.get_item_metadata(index)
	_looks.select(KitShelf.get_looks().find(_recipe.look))
	_ask_if(_has_own_work, _start_from.bind(look))


## Makes the shown character look like [param look], without anything that was chosen before.
func _start_from(look: String) -> void:
	_recipe = CharacterRecipe.new()
	_recipe.look = look
	_on_changed()
	_has_own_work = false


func _on_save_pressed() -> void:
	var wanted: String = CharacterRecipe.clean_name(_name.text)
	if wanted == "":
		wanted = _saved_as if _saved_as != "" else _find_free_name()
	_name.text = wanted
	if SavedCharacters.has(wanted) and wanted.nocasecmp_to(_saved_as) != 0:
		_ask("There is already a character called %s. Replace it?" % wanted, _save.bind(wanted))
	else:
		_save(wanted)


func _save(as_name: String) -> void:
	_recipe.display_name = as_name
	var error: Error = SavedCharacters.save(_recipe)
	if error != OK:
		_message.text = "Could not save %s: %s." % [as_name, error_string(error)]
		return
	_saved_as = as_name
	last_saved = as_name
	_is_unsaved = false
	_has_own_work = false
	_message.text = "Saved %s." % as_name
	_list_saved()


func _on_delete_pressed() -> void:
	_ask("Delete %s for good?" % _saved_as, _delete_shown)


func _delete_shown() -> void:
	var deleted: String = _saved_as
	var error: Error = SavedCharacters.delete(deleted)
	if error != OK:
		_message.text = "Could not delete %s: %s." % [deleted, error_string(error)]
		return
	_start_new()
	_message.text = "Deleted %s." % deleted
	if last_saved == deleted:
		last_saved = ""
	%New.grab_focus()


func _leave() -> void:
	_ask_if(_is_unsaved, _go_back)


func _go_back() -> void:
	if ResourceLoader.exists(_exit):
		get_tree().change_scene_to_file(_exit)
	else:
		get_tree().quit()


## Does [param action], but asks first if that would lose something.
func _ask_if(would_lose: bool, action: Callable) -> void:
	if would_lose:
		_ask("Your changes are not saved. Go on without them?", action)
	else:
		action.call()


func _ask(question: String, action: Callable) -> void:
	_after_yes = action
	_question.dialog_text = question
	_question.popup_centered()
	_question.get_cancel_button().grab_focus()
