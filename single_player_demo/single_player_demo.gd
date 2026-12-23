extends Node2D
## One local player on the Bell Gate map, with every character and all their animations to try.
##
## This is the demo of the Character Designer addon, moved into the game. Nothing here goes
## over the network.
##
## In the Inspector, set [member start_character] and add folders to [member character_folders];
## every character saved in those folders (and their subfolders) can be loaded.
## While playing, press Tab for the next character, 1 to 9 to pick one, or T to see it in
## the next art style. The panel on the right plays the character's animations.

## Character to start with. Leave empty to start with the first one found.
@export var start_character: CharacterDefinition
## Folders searched for saved characters.
@export var character_folders: PackedStringArray = [
	"res://characters", "res://addons/character_designer/presets"
]

## Art styles to try with T, after the character's own.
@export var styles: Array[ArtStyle] = []

## Falling below this height puts the player back at the start.
@export var fall_limit: float = 500.0

var _style: int = -1
var _characters: Array[CharacterDefinition] = []
var _current: int = 0
var _prop: StageProp
## The animation the prop was put up for.
var _prop_clip: ActionClip

@onready var _character: ProceduralCharacter2D = $Player/Character
@onready var _controls: CombatControls = $Player/CombatControls
@onready var _player: FighterController = $Player
@onready var _start: Vector2 = _player.position
@onready var _name_label: PromptLine = $Interface/CharacterName
@onready var _panel: AnimationPanel = $Interface/AnimationPanel


func _ready() -> void:
	_controls.about_to_play.connect(_prepare_stage)
	_character.action_finished.connect(_on_action_finished)
	for folder: String in character_folders:
		_collect_characters(folder)
	if start_character != null and not _characters.has(start_character):
		_characters.push_front(start_character)
	_show(maxi(_characters.find(start_character), 0))


func _physics_process(_delta: float) -> void:
	if _player.position.y > fall_limit:
		_return_to_start()


func _exit_tree() -> void:
	# The speed slider of the panel changes it for the whole game.
	Engine.time_scale = 1.0


func _unhandled_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo or _characters.is_empty():
		return
	if key.keycode == KEY_TAB:
		_show((_current + 1) % _characters.size())
	elif key.keycode == KEY_T:
		_style = wrapi(_style + 1, -1, styles.size())
		_show(_current)
	elif key.keycode >= KEY_1 and key.keycode <= KEY_9:
		var index: int = key.keycode - KEY_1
		if index < _characters.size():
			_show(index)


func _return_to_start() -> void:
	_character.stop_action()
	_clear_stage()
	if _player.stamina != null:
		_player.stamina.fill(_player.stamina_rules)
	_player.velocity = Vector2.ZERO
	_player.position = _start
	_player.reset_physics_interpolation()


func _show(index: int) -> void:
	if _characters.is_empty():
		_name_label.text = "No characters found"
		return
	_current = index
	_character.definition = _characters[index]
	_character.style_override = styles[_style] if _style >= 0 else null
	_panel.show_character(_character, _controls)
	var style: ArtStyle = _character.style_override
	if style == null:
		style = _characters[index].style
	_name_label.text = (
		"Character %d of %d: %s   [Tab] or [1] to [%d] switch      Style: %s   [T] switch"
		% [
			index + 1,
			_characters.size(),
			_characters[index].display_name,
			mini(_characters.size(), 9),
			style.display_name if style != null else "as painted"
		]
	)


## Puts up what the animation needs, such as a ladder, right in front of the character.
func _prepare_stage(clip: ActionClip) -> void:
	_clear_stage()
	_prop = StageProp.create_for(clip)
	_prop_clip = clip
	if _prop == null:
		return
	var unit: float = _character.get_leg_length() * _character.scale.x / 100.0
	_prop.position = _player.position
	_prop.scale = Vector2(unit * _character.get_facing(), unit)
	add_child(_prop)
	_player.position.y -= StageProp.START_HEIGHTS.get(clip.id, 0.0) * unit
	_player.reset_physics_interpolation()


func _on_action_finished(clip: ActionClip) -> void:
	# An animation that was broken off finishes after the prop of the next one is up.
	if _prop == null or clip != _prop_clip:
		return
	if clip.id == &"ledge_climb":
		_prop.become_solid()
	else:
		_clear_stage()


func _clear_stage() -> void:
	if is_instance_valid(_prop):
		_prop.leave()
	_prop = null


func _collect_characters(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for file: String in DirAccess.get_files_at(folder):
		var path: String = folder.path_join(file.trim_suffix(".remap"))
		if path.get_extension() != "tres":
			continue
		var loaded: CharacterDefinition = load(path) as CharacterDefinition
		if loaded != null and not _characters.has(loaded):
			_characters.append(loaded)
	for subfolder: String in DirAccess.get_directories_at(folder):
		_collect_characters(folder.path_join(subfolder))
