class_name JoinScreen
extends Control
## Where two players sit down, each with their own device, and pick a character.
##
## A controller joins with A, mouse and keyboard with Space or Enter. A single player can put the
## computer in the other seat. The fight starts once both are ready.

enum Command { NONE, ACCEPT, BACK, PREVIOUS, NEXT, COMPUTER, COMPUTER_PREVIOUS, COMPUTER_NEXT }

const KEYS: Dictionary[Key, Command] = {
	KEY_SPACE: Command.ACCEPT,
	KEY_ENTER: Command.ACCEPT,
	KEY_KP_ENTER: Command.ACCEPT,
	KEY_ESCAPE: Command.BACK,
	KEY_A: Command.PREVIOUS,
	KEY_LEFT: Command.PREVIOUS,
	KEY_D: Command.NEXT,
	KEY_RIGHT: Command.NEXT,
	KEY_C: Command.COMPUTER,
	KEY_W: Command.COMPUTER_PREVIOUS,
	KEY_UP: Command.COMPUTER_PREVIOUS,
	KEY_S: Command.COMPUTER_NEXT,
	KEY_DOWN: Command.COMPUTER_NEXT,
}
const BUTTONS: Dictionary[JoyButton, Command] = {
	JOY_BUTTON_A: Command.ACCEPT,
	JOY_BUTTON_START: Command.ACCEPT,
	JOY_BUTTON_B: Command.BACK,
	JOY_BUTTON_DPAD_LEFT: Command.PREVIOUS,
	JOY_BUTTON_DPAD_RIGHT: Command.NEXT,
	JOY_BUTTON_X: Command.COMPUTER,
	JOY_BUTTON_DPAD_UP: Command.COMPUTER_PREVIOUS,
	JOY_BUTTON_DPAD_DOWN: Command.COMPUTER_NEXT,
}
## A stick counts as pushed from here on, and as let go again below the second one.
const STICK_ON: float = 0.6
const STICK_OFF: float = 0.35
const START_WAIT: float = 0.8


## A seat with what its player has done so far.
class Place:
	extends RefCounted
	var seat: VersusSetup.Seat
	var index: int = 0
	var is_ready: bool = false


var _roster: Array[Roster.Entry] = []
## Null for an empty seat.
var _places: Array[Place] = [null, null]
## The axes of each controller that are pushed now, by controller and axis.
var _pushed: Dictionary[Vector2i, bool] = {}
var _start_in: float = START_WAIT

@onready var _panels: Array[SeatPanel] = [$Margin/List/Seats/Seat1, $Margin/List/Seats/Seat2]
@onready var _heading: Label = $Margin/List/Heading
@onready var _found: Label = $Margin/List/Found


func _ready() -> void:
	_roster = Roster.list()
	var rounds: int = VersusSetup.best_of
	_heading.text = "Endless rounds"
	if rounds > 0:
		_heading.text = "Best of %d rounds, first to win %d" % [rounds, rounds / 2 + 1]
	for index: int in _panels.size():
		_panels[index].set_title("Player %d" % (index + 1), VersusSetup.COLORS[index])
	_sit_down_again()
	Input.joy_connection_changed.connect(_on_gamepad_changed)
	_refresh()


func _process(delta: float) -> void:
	if not _places.all(func(place: Place) -> bool: return place != null and place.is_ready):
		_start_in = START_WAIT
		return
	_start_in -= delta
	if _start_in > 0.0:
		return
	set_process(false)
	set_process_input(false)
	_remember()
	get_tree().change_scene_to_file(VersusSetup.DUEL)


func _input(event: InputEvent) -> void:
	var command: Command = _read(event)
	if command == Command.NONE:
		return
	get_viewport().set_input_as_handled()
	var is_gamepad: bool = event is InputEventJoypadButton or event is InputEventJoypadMotion
	var kind: PlayerDevice.Kind = PlayerDevice.Kind.MOUSE_AND_KEYBOARD
	if is_gamepad:
		kind = PlayerDevice.Kind.GAMEPAD
	_obey(command, kind, event.device if is_gamepad else 0)
	if is_inside_tree():
		_refresh()


## Returns what [param event] asks for.
func _read(event: InputEvent) -> Command:
	var key: InputEventKey = event as InputEventKey
	if key != null:
		var code: Key = key.physical_keycode if key.physical_keycode else key.keycode
		return KEYS.get(code, Command.NONE) if key.pressed and not key.echo else Command.NONE
	var button: InputEventJoypadButton = event as InputEventJoypadButton
	if button != null:
		return BUTTONS.get(button.button_index, Command.NONE) if button.pressed else Command.NONE
	var stick: InputEventJoypadMotion = event as InputEventJoypadMotion
	if stick == null or not stick.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		return Command.NONE
	# One push is one step.
	var id: Vector2i = Vector2i(stick.device, stick.axis)
	if absf(stick.axis_value) < STICK_OFF:
		_pushed.erase(id)
	if absf(stick.axis_value) < STICK_ON or _pushed.has(id):
		return Command.NONE
	_pushed[id] = true
	if stick.axis == JOY_AXIS_LEFT_X:
		return Command.NEXT if stick.axis_value > 0.0 else Command.PREVIOUS
	return Command.COMPUTER_NEXT if stick.axis_value > 0.0 else Command.COMPUTER_PREVIOUS


func _obey(command: Command, kind: PlayerDevice.Kind, gamepad: int) -> void:
	var own: Place = _find_place(kind, gamepad)
	var computer: Place = _find_computer()
	if own == null:
		if command == Command.ACCEPT:
			_join(kind, gamepad)
		elif command == Command.BACK:
			_remember()
			get_tree().change_scene_to_file(VersusSetup.MENU)
		return
	match command:
		Command.ACCEPT:
			own.is_ready = true
		Command.BACK:
			_step_back(own)
		Command.PREVIOUS, Command.NEXT:
			if not own.is_ready:
				_browse(own, 1 if command == Command.NEXT else -1)
		Command.COMPUTER_PREVIOUS, Command.COMPUTER_NEXT:
			if computer != null:
				_browse(computer, 1 if command == Command.COMPUTER_NEXT else -1)
		Command.COMPUTER:
			if computer != null:
				_places[_places.find(computer)] = null
			elif _places.has(null):
				_add_computer()


## Takes a free seat, or that of the computer.
func _join(kind: PlayerDevice.Kind, gamepad: int) -> void:
	var free: int = _places.find(null)
	if free < 0:
		free = _places.find(_find_computer())
	if free < 0:
		return
	var place: Place = Place.new()
	place.seat = VersusSetup.Seat.new()
	place.seat.kind = kind
	place.seat.gamepad = gamepad
	_places[free] = place
	_pick(place, free % _roster.size())


func _add_computer() -> void:
	var free: int = _places.find(null)
	var place: Place = Place.new()
	place.seat = VersusSetup.Seat.new()
	place.seat.is_computer = true
	place.is_ready = true
	_places[free] = place
	_pick(place, randi() % _roster.size())


## Not ready any more, or gone. The computer does not stay alone.
func _step_back(place: Place) -> void:
	if place.is_ready:
		place.is_ready = false
		return
	_places[_places.find(place)] = null
	var computer: Place = _find_computer()
	if computer != null:
		_places[_places.find(computer)] = null


func _browse(place: Place, step: int) -> void:
	_pick(place, wrapi(place.index + step, 0, _roster.size()))


func _pick(place: Place, index: int) -> void:
	place.index = index
	place.seat.character = _roster[index].load_character()
	place.seat.character_name = _roster[index].name
	if place.seat.character == null:
		place.is_ready = false


func _find_place(kind: PlayerDevice.Kind, gamepad: int) -> Place:
	for place: Place in _places:
		if place == null or place.seat.is_computer or place.seat.kind != kind:
			continue
		if kind != PlayerDevice.Kind.GAMEPAD or place.seat.gamepad == gamepad:
			return place
	return null


func _find_computer() -> Place:
	for place: Place in _places:
		if place != null and place.seat.is_computer:
			return place
	return null


func _remember() -> void:
	VersusSetup.seats.clear()
	for place: Place in _places:
		if place != null:
			VersusSetup.seats.append(place.seat)


## Players who come back from a fight keep their seats and characters.
func _sit_down_again() -> void:
	var gamepads: Array[int] = Input.get_connected_joypads()
	var index: int = 0
	for seat: VersusSetup.Seat in VersusSetup.seats:
		var is_pad: bool = seat.kind == PlayerDevice.Kind.GAMEPAD and not seat.is_computer
		if seat.kind == PlayerDevice.Kind.ANY or is_pad and not seat.gamepad in gamepads:
			continue
		var place: Place = Place.new()
		place.seat = seat
		place.is_ready = seat.is_computer
		for number: int in _roster.size():
			if _roster[number].name == seat.character_name:
				place.index = number
				# It can have been changed in the creator since.
				_pick(place, number)
				break
		_places[index] = place
		index += 1
	if index == 1 and _find_computer() != null:
		_places = [null, null]


func _on_gamepad_changed(gamepad: int, is_connected_now: bool) -> void:
	var place: Place = _find_place(PlayerDevice.Kind.GAMEPAD, gamepad)
	if not is_connected_now and place != null:
		place.is_ready = false
		_step_back(place)
	_refresh()


func _refresh() -> void:
	var gamepads: Array[int] = Input.get_connected_joypads()
	_found.text = "Controllers found: %d" % gamepads.size()
	for gamepad: int in gamepads:
		_found.text += "    %d: %s" % [gamepad + 1, Input.get_joy_name(gamepad)]
	var has_player: bool = _places.any(func(place: Place) -> bool: return place != null)
	for index: int in _panels.size():
		var place: Place = _places[index]
		if place == null:
			var hint: String = "Controller: press A\nMouse and keyboard: press Space"
			if has_player:
				hint += "\nNobody there? C or X on a controller adds the computer"
			_panels[index].show_empty(hint)
			continue
		_panels[index].show_seat(place.seat, _describe_name(place), _describe_choices(place))


func _describe_name(place: Place) -> String:
	var entry: Roster.Entry = _roster[place.index]
	var line: String = "<  %s  >" % entry.name
	if place.is_ready and not place.seat.is_computer:
		line = entry.name
	if place.seat.character == null:
		return line + " (can't be read)"
	return line + ("  (yours)" if entry.is_saved else "")


func _describe_choices(place: Place) -> String:
	if place.seat.is_computer:
		return "Up and down: change its character\nC or X: take it out again"
	var is_pad: bool = place.seat.kind == PlayerDevice.Kind.GAMEPAD
	if place.is_ready:
		return "READY\n%s: not yet" % ("B" if is_pad else "Esc")
	if is_pad:
		return "Left and right: change character\nA: ready    B: leave"
	return "A/D or arrows: change character\nSpace: ready    Esc: leave"
