class_name JoinScreen
extends Control
## Where up to four players sit down, each with their own device, and pick a character.
##
## A controller joins with A, mouse and keyboard with Space or Enter. Free seats can go to the
## computer. On a phone or a tablet every seat has buttons, see [SeatButtons]. Anyone can go and make a character, and comes back with it. The fight starts a moment
## after everyone who sits here is ready, so that more can still join.
##
## Which fight that is, and how many it takes, is in [VersusSetup].

## Somebody asked for what is not possible now, such as another character while ready.
signal refused

enum Command {
	NONE, ACCEPT, BACK, PREVIOUS, NEXT, CREATE, STATS, COMPUTER, COMPUTER_PREVIOUS,
	COMPUTER_NEXT, DIFFICULTY
}

const KEYS: Dictionary[Key, Command] = {
	KEY_SPACE: Command.ACCEPT,
	KEY_ENTER: Command.ACCEPT,
	KEY_KP_ENTER: Command.ACCEPT,
	KEY_ESCAPE: Command.BACK,
	KEY_A: Command.PREVIOUS,
	KEY_LEFT: Command.PREVIOUS,
	KEY_D: Command.NEXT,
	KEY_RIGHT: Command.NEXT,
	KEY_E: Command.CREATE,
	KEY_TAB: Command.STATS,
	KEY_C: Command.COMPUTER,
	KEY_F: Command.DIFFICULTY,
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
	JOY_BUTTON_Y: Command.CREATE,
	JOY_BUTTON_RIGHT_SHOULDER: Command.STATS,
	JOY_BUTTON_X: Command.COMPUTER,
	JOY_BUTTON_LEFT_SHOULDER: Command.DIFFICULTY,
	JOY_BUTTON_DPAD_UP: Command.COMPUTER_PREVIOUS,
	JOY_BUTTON_DPAD_DOWN: Command.COMPUTER_NEXT,
}
## A stick counts as pushed from here on, and as let go again below the second one.
const STICK_ON: float = 0.6
const STICK_OFF: float = 0.35
## Time others have to join once everyone is ready, and with all seats taken.
const START_WAIT: float = 3.0
const FULL_START_WAIT: float = 0.8
const CREATOR: String = "res://character_creator/character_creator.tscn"


## A seat with what its player has done so far.
class Place:
	extends RefCounted
	var seat: VersusSetup.Seat
	var index: int = 0
	var is_ready: bool = false
	## Whether its player looks at the stats of their character.
	var has_stats: bool = false


## The number of the player who is in the character creator, or -1.
static var _creating: int = -1

var _roster: Array[Roster.Entry] = []
## Null for an empty seat.
var _places: Array[Place] = [null, null, null, null]
## The axes of each controller that are pushed now, by controller and axis.
var _pushed: Dictionary[Vector2i, bool] = {}
var _start_in: float = START_WAIT
## Those of each seat, on a phone or a tablet.
var _buttons: Array[SeatButtons] = []

@onready var _panels: Array[SeatPanel] = [
	$Margin/List/Seats/Seat1,
	$Margin/List/Seats/Seat2,
	$Margin/List/Seats/Seat3,
	$Margin/List/Seats/Seat4,
]
@onready var _status: Label = $Margin/List/Status
@onready var _create: Button = $Margin/List/Bottom/Create
@onready var _difficulty: Button = $Margin/List/Bottom/Difficulty
@onready var _heading: Label = $Margin/List/Heading
@onready var _found: Label = $Margin/List/Bottom/Found
@onready var _back: PromptLine = $Margin/List/Bottom/Back


func _ready() -> void:
	_roster = Roster.list()
	_heading.text = VersusSetup.mode_name
	for index: int in _panels.size():
		_panels[index].set_title("Player %d" % (index + 1), VersusSetup.COLORS[index])
	_sit_down_again()
	_welcome_back()
	var kind: PlayerDevice.Kind = PlayerDevice.Kind.MOUSE_AND_KEYBOARD
	if TouchScreen.is_main():
		kind = PlayerDevice.Kind.TOUCH
		_prepare_for_fingers()
	_create.pressed.connect(_obey.bind(Command.CREATE, kind, 0))
	_difficulty.pressed.connect(_change_difficulty)
	Input.joy_connection_changed.connect(_on_gamepad_changed)
	_refresh()


func _prepare_for_fingers() -> void:
	for index: int in _panels.size():
		_buttons.append(_panels[index].add_buttons())
		_buttons[index].pressed.connect(_on_seat_pressed.bind(index))
	_create.custom_minimum_size.y = SeatButtons.HIGH
	_difficulty.custom_minimum_size.y = SeatButtons.HIGH
	var leave: Button = Button.new()
	leave.text = "Main menu"
	leave.focus_mode = Control.FOCUS_NONE
	leave.custom_minimum_size = Vector2(200.0, SeatButtons.HIGH)
	leave.pressed.connect(_leave_to.bind(VersusSetup.MENU))
	_back.text = ""
	_back.add_child(leave)
	_back.custom_minimum_size.y = SeatButtons.HIGH


## Someone tapped a button on the seat [param index].
func _on_seat_pressed(command: Command, index: int) -> void:
	var place: Place = _places[index]
	if place != null and place.seat.is_computer:
		if command == Command.COMPUTER:
			_places[index] = null
		else:
			_browse(place, 1 if command == Command.NEXT else -1)
	elif place == null and command == Command.COMPUTER:
		_add_computer()
	else:
		_obey(command, PlayerDevice.Kind.TOUCH, 0)
	if is_inside_tree():
		_refresh()


func _process(delta: float) -> void:
	if not _is_everyone_ready():
		_start_in = FULL_START_WAIT if _find_free() < 0 else START_WAIT
		_status.text = _describe_status()
		return
	_start_in -= delta
	_status.text = "Starts in %d. Others can still join. %s to start now" % [
		ceili(_start_in), "Tap Start" if TouchScreen.is_main() else "Press again"
	]
	if _find_free() < 0:
		_status.text = "Everyone is ready"
	if _start_in <= 0.0:
		_leave_to(VersusSetup.arena)


func _is_everyone_ready() -> bool:
	var taken: Array[Place] = _get_taken()
	return taken.size() >= VersusSetup.fewest_players and taken.all(
		func(place: Place) -> bool: return place.is_ready
	)


func _get_taken() -> Array[Place]:
	return _places.filter(func(place: Place) -> bool: return place != null)


func _find_free() -> int:
	return _places.find(null)


## Goes on to [param scene]. Everyone keeps their seat for when they come back.
func _leave_to(scene: String) -> void:
	set_process(false)
	set_process_input(false)
	_remember()
	get_tree().change_scene_to_file(scene)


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


func _change_difficulty() -> void:
	Difficulty.choose_next()
	_refresh()


func _obey(command: Command, kind: PlayerDevice.Kind, gamepad: int) -> void:
	if command == Command.DIFFICULTY:
		Difficulty.choose_next()
		return
	var own: Place = _find_place(kind, gamepad)
	var computer: Place = _find_computer()
	if own == null:
		if command == Command.ACCEPT:
			if not _join(kind, gamepad):
				refused.emit()
		elif command == Command.BACK:
			_leave_to(VersusSetup.MENU)
		elif command == Command.CREATE and _join(kind, gamepad):
			_open_creator(_find_place(kind, gamepad))
		return
	match command:
		Command.ACCEPT:
			if own.is_ready and _is_everyone_ready():
				_start_in = 0.0
			own.is_ready = own.seat.character != null
		Command.CREATE:
			_open_creator(own)
		Command.STATS:
			own.has_stats = not own.has_stats
		Command.BACK:
			_step_back(own)
		Command.PREVIOUS, Command.NEXT:
			if own.is_ready:
				refused.emit()
			else:
				_browse(own, 1 if command == Command.NEXT else -1)
		Command.COMPUTER_PREVIOUS, Command.COMPUTER_NEXT:
			if computer != null:
				_browse(computer, 1 if command == Command.COMPUTER_NEXT else -1)
		Command.COMPUTER:
			if _find_free() >= 0 and VersusSetup.allows_computer:
				_add_computer()
			else:
				_send_computers_away()


## Takes a free seat, or that of a computer. Returns whether there was one.
func _join(kind: PlayerDevice.Kind, gamepad: int) -> bool:
	var free: int = _find_free()
	if free < 0:
		free = _places.find(_find_computer())
	if free < 0:
		return false
	var place: Place = Place.new()
	place.seat = VersusSetup.Seat.new()
	place.seat.number = free
	place.seat.kind = kind
	place.seat.gamepad = gamepad
	_places[free] = place
	_pick(place, free % _roster.size())
	return true


## The player comes back to their seat, as whoever they made.
func _open_creator(place: Place) -> void:
	_creating = place.seat.number
	CharacterCreator.next_exit = VersusSetup.JOIN_SCREEN
	_leave_to(CREATOR)


func _welcome_back() -> void:
	var player: int = _creating
	_creating = -1
	if player < 0 or _places[player] == null or CharacterCreator.last_saved == "":
		return
	var number: int = _find_entry(CharacterCreator.last_saved, true)
	if number >= 0:
		_pick(_places[player], number)


func _add_computer() -> void:
	var free: int = _find_free()
	var place: Place = Place.new()
	place.seat = VersusSetup.Seat.new()
	place.seat.number = free
	place.seat.is_computer = true
	place.is_ready = true
	_places[free] = place
	_pick(place, randi() % _roster.size())


func _send_computers_away() -> void:
	for number: int in _places.size():
		if _places[number] != null and _places[number].seat.is_computer:
			_places[number] = null


## Not ready any more, or gone. The computer does not stay alone.
func _step_back(place: Place) -> void:
	if place.is_ready:
		place.is_ready = false
		return
	_places[place.seat.number] = null
	if not _has_player():
		_send_computers_away()


func _browse(place: Place, step: int) -> void:
	_pick(place, wrapi(place.index + step, 0, _roster.size()))


func _pick(place: Place, index: int) -> void:
	place.index = index
	place.seat.character = _roster[index].load_character()
	place.seat.character_name = _roster[index].name
	place.seat.is_saved = _roster[index].is_saved
	if place.seat.character == null:
		place.is_ready = false


func _find_place(kind: PlayerDevice.Kind, gamepad: int) -> Place:
	for place: Place in _places:
		if place == null or place.seat.is_computer or place.seat.kind != kind:
			continue
		if kind != PlayerDevice.Kind.GAMEPAD or place.seat.gamepad == gamepad:
			return place
	return null


## Returns the last seat that the computer has, which is the one whose character can be changed.
func _find_computer() -> Place:
	for number: int in range(_places.size() - 1, -1, -1):
		if _places[number] != null and _places[number].seat.is_computer:
			return _places[number]
	return null


func _has_player() -> bool:
	return _get_taken().any(func(place: Place) -> bool: return not place.seat.is_computer)


## Returns where a character is in the roster, or -1.
func _find_entry(character_name: String, is_saved: bool) -> int:
	for number: int in _roster.size():
		if _roster[number].name == character_name and _roster[number].is_saved == is_saved:
			return number
	return -1


func _remember() -> void:
	VersusSetup.seats.clear()
	for place: Place in _get_taken():
		VersusSetup.seats.append(place.seat)


## Players who come back from a fight or the creator keep their seats and characters.
func _sit_down_again() -> void:
	var gamepads: Array[int] = Input.get_connected_joypads()
	for seat: VersusSetup.Seat in VersusSetup.seats:
		if seat.is_computer and not VersusSetup.allows_computer:
			continue
		var is_pad: bool = seat.kind == PlayerDevice.Kind.GAMEPAD and not seat.is_computer
		if seat.kind == PlayerDevice.Kind.ANY or is_pad and not seat.gamepad in gamepads:
			continue
		var place: Place = Place.new()
		place.seat = seat
		place.is_ready = seat.is_computer
		# It can have been changed or deleted in the creator since.
		_pick(place, maxi(_find_entry(seat.character_name, seat.is_saved), 0))
		_places[seat.number] = place
	if not _has_player():
		_send_computers_away()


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
	_difficulty.text = "%s: %s" % [
		"Computer" if VersusSetup.allows_computer else "Enemies", Difficulty.get_label()
	]
	for index: int in _panels.size():
		var place: Place = _places[index]
		if not _buttons.is_empty():
			var can_browse: bool = place != null and (place.seat.is_computer or not place.is_ready)
			_buttons[index].offer(_find_offers(place), can_browse and _is_for_fingers(place))
		if place == null:
			var hint: String = "Press (A)\nor [Space] to join"
			if _has_player() and VersusSetup.allows_computer:
				hint += "\n\n(X) or [C] to add\nthe computer"
			if TouchScreen.is_main():
				hint = "(A) to join\nwith a controller"
			_panels[index].show_empty(hint)
			continue
		_panels[index].show_seat(
			place.seat, _describe_name(place), _describe_choices(place), place.is_ready,
			_shows_stats(place)
		)


## Returns what the buttons for fingers do at [param place], by what they say. Those who hold something else
## have no use for them.
func _find_offers(place: Place) -> Dictionary[Command, String]:
	if place == null:
		if _find_place(PlayerDevice.Kind.TOUCH, 0) == null:
			return {Command.ACCEPT: "Tap to join"}
		if VersusSetup.allows_computer:
			return {Command.COMPUTER: "Add the computer"}
		return {}
	if place.seat.is_computer:
		return {Command.COMPUTER: "Send away"}
	if not _is_for_fingers(place):
		return {}
	var stats: String = "Hide" if place.has_stats else "Stats"
	if not place.is_ready:
		return {Command.BACK: "Leave", Command.STATS: stats, Command.ACCEPT: "Ready"}
	if not _is_everyone_ready():
		return {Command.BACK: "Not yet", Command.STATS: stats}
	return {Command.BACK: "Not yet", Command.STATS: stats, Command.ACCEPT: "Start"}


func _is_for_fingers(place: Place) -> bool:
	return place.seat.is_computer or place.seat.kind == PlayerDevice.Kind.TOUCH


## The computer has no button for it, so its stats are open while those of any player are.
func _shows_stats(place: Place) -> bool:
	if not place.seat.is_computer:
		return place.has_stats
	return _get_taken().any(func(other: Place) -> bool: return other.has_stats)


func _describe_status() -> String:
	var missing: int = VersusSetup.fewest_players - _get_taken().size()
	if missing > 0:
		return "%d more to start, and up to %d can play" % [missing, VersusSetup.MOST_PLAYERS]
	return "Starts once everyone who joined is ready"


func _describe_name(place: Place) -> String:
	var entry: Roster.Entry = _roster[place.index]
	var line: String = "‹   %s   ›" % (entry.name + (" (yours)" if entry.is_saved else ""))
	if place.is_ready and not place.seat.is_computer:
		line = entry.name
	if place.seat.character == null:
		return line + " (can't be read)"
	return line


func _describe_choices(place: Place) -> String:
	if not _buttons.is_empty() and _is_for_fingers(place):
		return ""
	if place.seat.is_computer:
		var lines: PackedStringArray = []
		if place == _find_computer():
			lines.append("[W] [S] or (D-pad) change it")
			lines.append("[F] or (LB) easy, normal or hard")
		if _find_free() < 0:
			lines.append("[C] or (X) send computers away")
		return "\n".join(lines)
	var is_pad: bool = place.seat.kind == PlayerDevice.Kind.GAMEPAD
	var stats: String = "%s %s" % ["(RB)" if is_pad else "[Tab]", "hide stats" if place.has_stats else "stats"]
	if place.is_ready:
		return "%s not yet   %s" % ["(B)" if is_pad else "[Esc]", stats]
	if is_pad:
		return "(LS) change   (Y) create\n(A) ready   (B) leave   %s" % stats
	return "[A] [D] change   [E] create\n[Space] ready   [Esc] leave   %s" % stats
