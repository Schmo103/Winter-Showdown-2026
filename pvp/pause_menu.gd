class_name PauseMenu
extends HungSlab
## Stops the fight and offers what can be done, also once the match is over. The mouse, the arrow
## keys and every controller work in it. Ice closes in on the screen while the fight stands still.

signal resumed
signal opened

const FREEZE_TIME: float = 0.7
## The last ice has to lose its white too, see ice.gdshader.
const FROZEN: float = 1.2

@export var title: Label
@export var resume_button: Button
@export var rematch_button: Button
@export var characters_button: Button
@export var gore_button: Button
@export var sound_button: Button
@export var difficulty_button: Button
@export var menu_button: Button
@export var frost: CanvasItem

var _was_mouse_hidden: bool = false
## True once the match is over: there is nothing to go back to.
var _is_final: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	add_to_group(PlayerDevice.MENU_GROUP)
	resume_button.pressed.connect(close)
	rematch_button.pressed.connect(_go_to.bind(VersusSetup.arena))
	characters_button.pressed.connect(_go_to.bind(VersusSetup.JOIN_SCREEN))
	gore_button.pressed.connect(_change_gore)
	sound_button.pressed.connect(_change_sound)
	difficulty_button.pressed.connect(_change_difficulty)
	menu_button.pressed.connect(_go_to.bind(VersusSetup.MENU))


func _exit_tree() -> void:
	if visible:
		get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if _is_final or event.is_echo() or not event.is_action_pressed(ControlLayout.PAUSE):
		return
	get_viewport().set_input_as_handled()
	if visible:
		close()
	else:
		open("Paused")


## Stops the game under [param heading]. With [param is_final] it can't go on from here.
func open(heading: String, is_final: bool = false) -> void:
	if _is_final:
		return
	_is_final = is_final
	title.text = heading
	resume_button.visible = not is_final
	_show_gore()
	_show_sound()
	_show_difficulty()
	if not visible:
		_was_mouse_hidden = Input.mouse_mode == Input.MOUSE_MODE_HIDDEN
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	_let_freeze()
	opened.emit()
	# The fallen body and the winner go on moving behind the end of a match.
	get_tree().paused = not is_final
	(rematch_button if is_final else resume_button).grab_focus()


func _let_freeze() -> void:
	var freeze: Tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	freeze.tween_property(frost.material, ^"shader_parameter/grown", FROZEN, FREEZE_TIME).from(0.0)


func close() -> void:
	hide()
	get_tree().paused = false
	if _was_mouse_hidden:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	resumed.emit()


func _change_gore() -> void:
	Gore.choose_next()
	_show_gore()


func _show_gore() -> void:
	gore_button.text = "Blood and gore: %s" % Gore.get_label()


func _change_sound() -> void:
	Sounds.choose_next()
	_show_sound()


func _show_sound() -> void:
	sound_button.text = "Sound: %s" % Sounds.get_label()


func _change_difficulty() -> void:
	Difficulty.choose_next()
	_show_difficulty()


func _show_difficulty() -> void:
	# Players among themselves have no use for it.
	difficulty_button.visible = VersusSetup.has_computers()
	difficulty_button.text = "Computer fighters: %s" % Difficulty.get_label()


func _go_to(scene: String) -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(scene)
