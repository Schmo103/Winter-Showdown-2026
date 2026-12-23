class_name VersusSetup
extends RefCounted
## What was chosen in the menus for the next fight. It outlives the change from one scene to the
## next.


## Who plays one of the fighters, and as whom.
class Seat:
	extends RefCounted
	## True for a fighter that the computer plays.
	var is_computer: bool = false
	var kind: PlayerDevice.Kind = PlayerDevice.Kind.MOUSE_AND_KEYBOARD
	var gamepad: int = 0
	var character: CharacterDefinition
	var character_name: String = ""

	func get_device_name() -> String:
		if is_computer:
			return "Computer"
		if kind == PlayerDevice.Kind.MOUSE_AND_KEYBOARD:
			return "Mouse and keyboard"
		var pad_name: String = Input.get_joy_name(gamepad)
		return "Controller %d%s" % [gamepad + 1, " (%s)" % pad_name if pad_name else ""]


const PLAYERS: int = 2
const COLORS: Array[Color] = [Color(1.0, 0.62, 0.3), Color(0.42, 0.78, 1.0)]
const MENU: String = "res://menu/main_menu.tscn"
const JOIN_SCREEN: String = "res://menu/join_screen.tscn"
const DUEL: String = "res://pvp/duel.tscn"

## The match goes to whoever wins most of this many rounds. 0 goes on without an end.
static var best_of: int = 5
static var seats: Array[Seat] = []
