class_name Difficulty
extends RefCounted
## How well the computer fights. The player picks it, and it is remembered for the next time.
##
## It changes only how the computer plays: how soon it sees something, how often it blocks and finishes a
## combo. Its health and damage stay the same. [FighterBrain] has the numbers for normal, and [Traits] what
## the other levels make of them. A change counts at once, also in the middle of a fight.

enum Level { EASY, NORMAL, HARD }

const NAMES: Dictionary[Level, String] = {
	Level.EASY: "easy", Level.NORMAL: "normal", Level.HARD: "hard"
}
const SECTION: String = "game"
const KEY: String = "difficulty"


## What a level does to the numbers of [FighterBrain]. Most are multiplied with them.
class Traits:
	extends RefCounted
	var reaction: float = 1.0
	## How often it answers a blow, breaks out of a combo, and holds its guard up.
	var defense: float = 1.0
	## Time between two attacks.
	var pause: float = 1.0
	## How often it goes on with a combo, strikes back after a block and kicks back.
	var offense: float = 1.0
	## How often it blocks the wrong way.
	var misreads: float = 1.0
	## Added to its skill.
	var skill: float = 0.0


static var _level: Level = Level.NORMAL
static var _is_loaded: bool = false
static var _traits: Dictionary[Level, Traits] = {
	Level.EASY: _easy(), Level.NORMAL: Traits.new(), Level.HARD: _hard()
}


static func _easy() -> Traits:
	var traits: Traits = Traits.new()
	traits.reaction = 1.5
	traits.defense = 0.5
	traits.pause = 1.7
	traits.offense = 0.35
	traits.misreads = 1.6
	traits.skill = -0.3
	return traits


static func _hard() -> Traits:
	var traits: Traits = Traits.new()
	traits.reaction = 0.6
	traits.defense = 1.7
	traits.pause = 0.6
	traits.offense = 1.6
	traits.misreads = 0.4
	traits.skill = 0.25
	return traits


static func get_level() -> Level:
	if not _is_loaded:
		_is_loaded = true
		var file: ConfigFile = ConfigFile.new()
		if file.load(GameSettings.FILE) == OK:
			var saved: Variant = file.get_value(SECTION, KEY, Level.NORMAL)
			if saved is int and NAMES.has(saved):
				_level = saved
	return _level


static func set_level(level: Level) -> void:
	_level = level
	_is_loaded = true
	var file: ConfigFile = ConfigFile.new()
	file.load(GameSettings.FILE)
	file.set_value(SECTION, KEY, level)
	var error: Error = file.save(GameSettings.FILE)
	if error != OK:
		push_warning("Could not save %s: %s" % [GameSettings.FILE, error_string(error)])


## Goes on to the next level, from easy up to hard and around.
static func choose_next() -> void:
	set_level(posmod(get_level() + 1, NAMES.size()) as Level)


static func get_label() -> String:
	return NAMES[get_level()]


static func get_traits() -> Traits:
	return _traits[get_level()]
