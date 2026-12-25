class_name CharacterCreator
extends Control
## The screen where a player makes characters and saves them for the fights.
##
## It changes a [CharacterRecipe] and shows what that makes. [SavedCharacters] keeps the finished
## ones.

const MENU: String = "res://menu/main_menu.tscn"
const NEW_NAME: String = "Fighter %d"
const STATS_TIME: float = 0.2
## Seconds between two readings of the stats while a slider moves. Each builds the fighter once more.
const STATS_PAUSE: float = 0.15

## Where Back leads to, or "" for the main menu. It counts once.
static var next_exit: String = ""
## The name of the character that was saved last since the screen was opened, or "".
static var last_saved: String = ""
## Whether the stats are open, also the next time.
static var _has_stats: bool = true

var _recipe: CharacterRecipe
## The name the shown character is saved under, or "" if it is new.
var _saved_as: String = ""
## Whether something is not saved yet, and whether the player chose any of that by hand.
var _is_unsaved: bool = false
var _has_own_work: bool = false
## Whether the character has to be built again.
var _is_stale: bool = false
## Whether the stats are of an older character, and seconds until they may be read again.
var _are_stats_stale: bool = false
var _stats_wait: float = 0.0
var _opening: Tween
var _stats_button: Button
## Whether the player used a gamepad last.
var _is_pad: bool = false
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
@onready var _stats: StatsSlab = %Stats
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
	# Fingers can hardly put the caret where they want it.
	_name.select_all_on_focus = TouchScreen.is_main()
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
	if _has_stats:
		_stats.custom_minimum_size.y = StatsSlab.WIDE_HIGH
	_stats.visible = _has_stats
	%Surprise.grab_focus()


func _exit_tree() -> void:
	get_window().gui_embed_subwindows = _embedded_before


## Builds the character at most once per frame, however fast a slider moves.
func _process(delta: float) -> void:
	if _is_stale:
		_is_stale = false
		_show_recipe()
	_stats_wait -= delta
	if _are_stats_stale and _has_stats and _stats_wait <= 0.0:
		_show_stats()


## Watches what the player holds, so that the combos show its buttons.
func _input(event: InputEvent) -> void:
	var was_pad: bool = _is_pad
	if event is InputEventJoypadButton:
		_is_pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		_is_pad = false
	if was_pad != _is_pad:
		_are_stats_stale = true
		_stats_button.text = "Stats (X)" if _is_pad else "Stats"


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
	elif button.button_index == JOY_BUTTON_X:
		_open_stats(not _has_stats)


func _turn_page(step: int) -> void:
	_tabs.current_tab = posmod(_tabs.current_tab + step, _tabs.get_tab_count())
	_tabs.get_tab_bar().grab_focus()


func _add_moves() -> void:
	var choice: ButtonGroup = ButtonGroup.new()
	for move: CharacterPreview.Move in CharacterPreview.Move.values():
		var button: Button = Button.new()
		button.text = CharacterPreview.NAMES[move]
		button.theme_type_variation = &"SmallButton"
		TouchScreen.make_room(button)
		button.toggle_mode = true
		button.button_group = choice
		button.button_pressed = move == CharacterPreview.Move.STAND
		button.pressed.connect(_preview.play.bind(move))
		_moves.add_child(button)
	_stats_button = Button.new()
	_stats_button.text = "Stats"
	_stats_button.tooltip_text = "Show or hide the stats and combos. X on a gamepad."
	_stats_button.theme_type_variation = &"SmallButton"
	TouchScreen.make_room(_stats_button)
	_stats_button.toggle_mode = true
	_stats_button.button_pressed = _has_stats
	_stats_button.toggled.connect(_open_stats)
	_moves.add_child(_stats_button)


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
	_are_stats_stale = true


## Opens or closes the stats, which leaves more room for the character.
func _open_stats(is_open: bool) -> void:
	_has_stats = is_open
	_stats_button.set_pressed_no_signal(is_open)
	if _opening != null:
		_opening.kill()
	_opening = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var high: float = StatsSlab.WIDE_HIGH if is_open else 0.0
	_stats.show()
	_opening.tween_property(_stats, ^"custom_minimum_size:y", high, STATS_TIME)
	if is_open:
		_show_stats()
	else:
		_opening.tween_callback(_stats.hide)


## Shows what the character is worth in a fight, with the buttons of what the player holds.
func _show_stats() -> void:
	_stats_wait = STATS_PAUSE
	_are_stats_stale = false
	_stats.show_character(_preview.character.definition, _is_pad)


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
