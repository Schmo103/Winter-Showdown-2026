class_name VersusSetup
extends RefCounted
## What was chosen in the menus for the next fight. It outlives the change from one scene to the
## next.


## Who plays one of the fighters, and as whom.
class Seat:
	extends RefCounted
	## The place on the join screen, from 0. It gives the player their number and color, and stays
	## the same when someone before them leaves.
	var number: int = 0
	## True for a fighter that the computer plays.
	var is_computer: bool = false
	var kind: PlayerDevice.Kind = PlayerDevice.Kind.MOUSE_AND_KEYBOARD
	var gamepad: int = 0
	var character: CharacterDefinition
	var character_name: String = ""
	## Whether a player made the character. One of the game can have the same name.
	var is_saved: bool = false

	func get_color() -> Color:
		return COLORS[number]

	func get_player_name() -> String:
		return "Player %d" % (number + 1)

	func get_device_name() -> String:
		if is_computer:
			return "Computer"
		if kind == PlayerDevice.Kind.MOUSE_AND_KEYBOARD:
			return "Mouse and keyboard"
		if kind == PlayerDevice.Kind.TOUCH:
			return "Touch"
		var pad_name: String = Input.get_joy_name(gamepad)
		return "Controller %d%s" % [gamepad + 1, " (%s)" % pad_name if pad_name else ""]


const MOST_PLAYERS: int = 4
const COLORS: Array[Color] = [
	Color(0.95, 0.86, 0.66), Color(0.42, 0.78, 1.0), Color(0.62, 0.92, 0.42), Color(0.95, 0.55, 0.9)
]
const MENU: String = "res://menu/main_menu.tscn"
const JOIN_SCREEN: String = "res://menu/join_screen.tscn"
const DUEL: String = "res://pvp/duel.tscn"
const SURVIVAL: String = "res://survival/survival.tscn"

## The match goes to whoever wins most of this many rounds. 0 goes on without an end.
static var best_of: int = 5
## One for each player who joined, in the order of their numbers.
static var seats: Array[Seat] = []
## The scene the join screen starts, and what it says above the seats.
static var arena: String = DUEL
static var mode_name: String = "Versus"
static var fewest_players: int = 2
static var allows_computer: bool = true


## Everyone against everyone, over [param rounds] rounds.
static func choose_versus(rounds: int) -> void:
	best_of = rounds
	arena = DUEL
	fewest_players = 2
	allows_computer = true
	mode_name = "Endless rounds"
	if rounds > 0:
		mode_name = "Best of %d rounds, first to win %d" % [rounds, rounds / 2 + 1]


## Everyone together against the waves.
static func choose_survival() -> void:
	arena = SURVIVAL
	fewest_players = 1
	allows_computer = false
	mode_name = "Survive the waves together"


## Returns whether the computer plays anyone in the next fight. The waves are all its own.
static func has_computers() -> bool:
	return arena == SURVIVAL or seats.any(func(seat: Seat) -> bool: return seat.is_computer)
