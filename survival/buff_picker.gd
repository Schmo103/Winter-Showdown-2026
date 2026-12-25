class_name BuffPicker
extends HungSlab
## Lets every player pick one of a few buffs, each with their own device and all at the same time.

## Emitted once everyone has picked.
signal finished

enum Command { NONE, UP, DOWN, ACCEPT, FIRST, SECOND, THIRD }

const CHOICES: int = 3
const KEYS: Dictionary[Key, Command] = {
	KEY_W: Command.UP,
	KEY_UP: Command.UP,
	KEY_A: Command.UP,
	KEY_LEFT: Command.UP,
	KEY_S: Command.DOWN,
	KEY_DOWN: Command.DOWN,
	KEY_D: Command.DOWN,
	KEY_RIGHT: Command.DOWN,
	KEY_SPACE: Command.ACCEPT,
	KEY_ENTER: Command.ACCEPT,
	KEY_KP_ENTER: Command.ACCEPT,
	KEY_1: Command.FIRST,
	KEY_2: Command.SECOND,
	KEY_3: Command.THIRD,
}
const BUTTONS: Dictionary[JoyButton, Command] = {
	JOY_BUTTON_DPAD_UP: Command.UP,
	JOY_BUTTON_DPAD_LEFT: Command.UP,
	JOY_BUTTON_DPAD_DOWN: Command.DOWN,
	JOY_BUTTON_DPAD_RIGHT: Command.DOWN,
	JOY_BUTTON_A: Command.ACCEPT,
}
## Buttons that were still being hammered in the fight do not count for this long.
const DEAF_FOR: float = 0.7
## Whoever has not picked by then gets what is marked.
const PATIENCE: float = 60.0
const WARNS_FROM: float = 15.0
const STICK_ON: float = 0.6
const STICK_OFF: float = 0.35


class Choice:
	extends RefCounted
	var seat: VersusSetup.Seat
	var build: PlayerBuild
	var buffs: Array[Buff] = []
	var marked: int = 0
	var is_done: bool = false
	var cards: Array[BuffCard] = []
	var hint: PromptLine
	var pushed: bool = false


var _choices: Array[Choice] = []
var _time: float = 0.0

@onready var _heading: Label = $Margin/List/Heading
@onready var _columns: HBoxContainer = $Margin/List/Columns


func _ready() -> void:
	# Gives the mouse back while it is open.
	add_to_group(PlayerDevice.MENU_GROUP)
	hide()
	set_process(false)
	set_process_input(false)


## Shows what [param seats], the players of [param builds], can pick, under [param heading].
func open(
	heading: String, seats: Array[VersusSetup.Seat], builds: Array[PlayerBuild]
) -> void:
	_heading.text = heading
	_time = 0.0
	_choices.clear()
	for column: Node in _columns.get_children():
		_columns.remove_child(column)
		column.queue_free()
	for index: int in seats.size():
		var choice: Choice = Choice.new()
		choice.seat = seats[index]
		choice.build = builds[index]
		choice.buffs = builds[index].offer(CHOICES)
		choice.is_done = choice.buffs.is_empty()
		_choices.append(choice)
		_add_column(choice, choice.seat.get_player_name(), choice.seat.get_color())
	show()
	set_process(true)
	set_process_input(true)
	_refresh()


func _add_column(choice: Choice, title: String, color: Color) -> void:
	var column: VBoxContainer = VBoxContainer.new()
	column.custom_minimum_size.x = 270.0
	column.add_theme_constant_override(&"separation", 8)
	var name_label: Label = Label.new()
	name_label.text = title
	name_label.theme_type_variation = &"TitleLabel"
	name_label.add_theme_font_size_override(&"font_size", 25)
	name_label.modulate = color
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(name_label)
	for index: int in choice.buffs.size():
		var card: BuffCard = BuffCard.new()
		var buff: Buff = choice.buffs[index]
		card.setup(index + 1, buff, choice.build.taken.get(buff.id, 0))
		column.add_child(card)
		choice.cards.append(card)
	choice.hint = PromptLine.new()
	choice.hint.alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(choice.hint)
	_columns.add_child(column)


func _process(delta: float) -> void:
	_time += delta
	var left: float = PATIENCE - _time
	if left <= 0.0:
		for choice: Choice in _choices:
			_finish(choice)
	if left < WARNS_FROM:
		_refresh()
	if _choices.all(func(choice: Choice) -> bool: return choice.is_done):
		hide()
		set_process(false)
		set_process_input(false)
		finished.emit()


func _input(event: InputEvent) -> void:
	for choice: Choice in _choices:
		if choice.is_done or not _is_from(event, choice.seat):
			continue
		if event is InputEventMouse:
			_point(event as InputEventMouse, choice)
			continue
		var command: Command = _read(event, choice)
		if command == Command.NONE:
			continue
		get_viewport().set_input_as_handled()
		_obey(command, choice)
	_refresh()


func _obey(command: Command, choice: Choice) -> void:
	match command:
		Command.UP, Command.DOWN:
			var step: int = 1 if command == Command.DOWN else -1
			choice.marked = wrapi(choice.marked + step, 0, choice.buffs.size())
		Command.ACCEPT:
			if _time >= DEAF_FOR:
				_finish(choice)
		_:
			var index: int = command - Command.FIRST
			if index < choice.buffs.size():
				choice.marked = index


func _point(event: InputEventMouse, choice: Choice) -> void:
	for index: int in choice.cards.size():
		if not choice.cards[index].get_global_rect().has_point(event.position):
			continue
		choice.marked = index
		var button: InputEventMouseButton = event as InputEventMouseButton
		if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
			if _time >= DEAF_FOR:
				_finish(choice)


func _finish(choice: Choice) -> void:
	if choice.is_done:
		return
	choice.is_done = true
	choice.build.take(choice.buffs[choice.marked])


func _is_from(event: InputEvent, seat: VersusSetup.Seat) -> bool:
	if seat.kind == PlayerDevice.Kind.ANY:
		return true
	var is_pad: bool = event is InputEventJoypadButton or event is InputEventJoypadMotion
	if seat.kind == PlayerDevice.Kind.GAMEPAD:
		return is_pad and event.device == seat.gamepad
	return not is_pad


func _read(event: InputEvent, choice: Choice) -> Command:
	var key: InputEventKey = event as InputEventKey
	if key != null:
		var code: Key = key.physical_keycode if key.physical_keycode else key.keycode
		return KEYS.get(code, Command.NONE) if key.pressed and not key.echo else Command.NONE
	var button: InputEventJoypadButton = event as InputEventJoypadButton
	if button != null:
		return BUTTONS.get(button.button_index, Command.NONE) if button.pressed else Command.NONE
	var stick: InputEventJoypadMotion = event as InputEventJoypadMotion
	if stick == null or stick.axis != JOY_AXIS_LEFT_Y:
		return Command.NONE
	# One push is one step.
	if absf(stick.axis_value) < STICK_OFF:
		choice.pushed = false
	if absf(stick.axis_value) < STICK_ON or choice.pushed:
		return Command.NONE
	choice.pushed = true
	return Command.DOWN if stick.axis_value > 0.0 else Command.UP


func _refresh() -> void:
	for choice: Choice in _choices:
		for index: int in choice.cards.size():
			choice.cards[index].show_state(index == choice.marked, choice.is_done)
		var is_pad: bool = choice.seat.kind == PlayerDevice.Kind.GAMEPAD
		choice.hint.text = "(LS) look   (A) pick" if is_pad else "[Click]   or [1] [2] [3] and [Space]"
		if not is_pad and TouchScreen.is_main():
			choice.hint.text = "Tap one to pick it"
		if choice.is_done:
			choice.hint.text = "Ready"
		elif PATIENCE - _time < WARNS_FROM:
			choice.hint.text += "    %d" % ceili(maxf(PATIENCE - _time, 0.0))
