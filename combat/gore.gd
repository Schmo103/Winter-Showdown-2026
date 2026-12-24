class_name Gore
extends RefCounted
## How much blood and gore the player wants to see. Remembered for the next time.
##
## It changes only what is seen, never what a blow does. A limb that is lost is lost at every level:
## where it does not come off, it hangs down and is of no use.

enum Level {
	## No blood and no wounds. Limbs stay on.
	OFF,
	## Blood and wounds, but limbs stay on.
	BLOOD,
	## Everything.
	FULL,
}

const NAMES: Dictionary[Level, String] = {
	Level.OFF: "off", Level.BLOOD: "blood, no lost limbs", Level.FULL: "full"
}
const SECTION: String = "game"
const KEY: String = "gore"
## Whoever shows any of this is in this group and has a method [code]follow_gore[/code], which is
## called when the level changes.
const GROUP: StringName = &"shows_gore"

static var _level: Level = Level.FULL
static var _is_loaded: bool = false


static func get_level() -> Level:
	if not _is_loaded:
		_is_loaded = true
		var file: ConfigFile = ConfigFile.new()
		if file.load(GameSettings.FILE) == OK:
			var saved: Variant = file.get_value(SECTION, KEY, Level.FULL)
			if saved is int and NAMES.has(saved):
				_level = saved
	return _level


## Changes the level at once, also in the middle of a fight, and saves it.
static func set_level(level: Level) -> void:
	var before: Level = get_level()
	_level = level
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if level < before:
		# Limbs, and things with blood on them.
		tree.call_group(LoosePiece.GROUP, &"queue_free")
	tree.call_group(GROUP, &"follow_gore")
	var file: ConfigFile = ConfigFile.new()
	file.load(GameSettings.FILE)
	file.set_value(SECTION, KEY, level)
	var error: Error = file.save(GameSettings.FILE)
	if error != OK:
		push_warning("Could not save %s: %s" % [GameSettings.FILE, error_string(error)])


## Goes on to the next level, from full down to off and around.
static func choose_next() -> void:
	set_level(posmod(get_level() - 1, NAMES.size()) as Level)


static func get_label() -> String:
	return NAMES[get_level()]


static func has_blood() -> bool:
	return get_level() != Level.OFF


static func cuts_off_limbs() -> bool:
	return get_level() == Level.FULL
