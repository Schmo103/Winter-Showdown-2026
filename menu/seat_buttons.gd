class_name SeatButtons
extends Control
## The buttons on a [SeatPanel] for whoever plays with fingers, in place of its line about keys.

signal pressed(command: JoinScreen.Command)

const HIGH: float = 56.0
const ARROW: Vector2 = Vector2(58.0, 92.0)
const ARROWS_AT: float = 230.0
const ARROW_SIZE: int = 44
const SIDE: float = 4.0
const GAP: int = 6

var _arrows: Array[Button] = []
var _row: HBoxContainer = HBoxContainer.new()
## What the buttons of the row say now.
var _shown: Dictionary[JoinScreen.Command, String] = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_arrows = [_add("‹", JoinScreen.Command.PREVIOUS, self), _add("›", JoinScreen.Command.NEXT, self)]
	for arrow: Button in _arrows:
		arrow.size = ARROW
		arrow.add_theme_font_size_override(&"font_size", ARROW_SIZE)
	_row.add_theme_constant_override(&"separation", GAP)
	add_child(_row)


func _ready() -> void:
	resized.connect(_place)
	_place()


## Offers [param commands] by what their buttons say, and with [param browses] the arrows to another
## character.
func offer(commands: Dictionary[JoinScreen.Command, String], browses: bool) -> void:
	for arrow: Button in _arrows:
		arrow.visible = browses
	if commands == _shown:
		return
	_shown = commands
	for button: Node in _row.get_children():
		_row.remove_child(button)
		button.queue_free()
	for command: JoinScreen.Command in commands:
		var button: Button = _add(commands[command], command, _row)
		button.custom_minimum_size.y = HIGH
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Puts the row of buttons [param top] below the upper edge.
func set_row_top(top: float) -> void:
	_row.position.y = top


func _place() -> void:
	_arrows[0].position = Vector2(SIDE, ARROWS_AT)
	_arrows[1].position = Vector2(size.x - SIDE - ARROW.x, ARROWS_AT)
	_row.position.x = SIDE
	_row.size.x = size.x - SIDE * 2.0


func _add(text: String, command: JoinScreen.Command, parent: Node) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(func() -> void: pressed.emit(command))
	parent.add_child(button)
	return button
