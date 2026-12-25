class_name Detail
extends RefCounted
## How finely everything is drawn, for computers whose graphics chip is weak. Remembered for the next time.
##
## It changes only what is seen, never how a fight goes. Below [constant Level.FULL] the picture has fewer lines
## and is stretched to the screen, see [SmallScreen], fighters are inked with a simpler shader, and the sky
## stands still.

enum Level {
	## The fewest lines, and no snow, smoke or firelight.
	LOWEST,
	LOW,
	## Everything, as sharp as the screen is.
	FULL,
}

const NAMES: Dictionary[Level, String] = {
	Level.LOWEST: "fastest", Level.LOW: "fast", Level.FULL: "best"
}
## Most lines of the picture.
const LINES: Dictionary[Level, int] = {Level.LOWEST: 432, Level.LOW: 640, Level.FULL: 0}
const SECTION: String = "window"
const KEY: String = "detail"
## Whoever looks different at another level is in this group and has a method [code]follow_detail[/code], which
## is called when the level changes.
const GROUP: StringName = &"shows_detail"
## What is only there above [constant Level.LOWEST].
const EXTRA_GROUP: StringName = &"extra_detail"
## The style of all fighters.
const STYLE: String = "res://addons/character_designer/presets/styles/heavy_ink.tres"
const QUICK_FINISH: Shader = preload("res://ui/quick_ink.gdshader")

static var _level: Level = Level.FULL
static var _is_loaded: bool = false
## Kept, or the change would be forgotten with it.
static var _style: ArtStyle
static var _full_finish: Shader
static var _full_grit: float


static func get_level() -> Level:
	if not _is_loaded:
		_is_loaded = true
		var file: ConfigFile = ConfigFile.new()
		if file.load(GameSettings.FILE) == OK:
			var saved: Variant = file.get_value(SECTION, KEY, Level.FULL)
			if saved is int and NAMES.has(saved):
				_level = saved
	return _level


static func is_full() -> bool:
	return get_level() == Level.FULL


## Changes the level at once, also in the middle of a fight, and saves it.
static func set_level(level: Level) -> void:
	get_level()
	_level = level
	apply()
	var file: ConfigFile = ConfigFile.new()
	file.load(GameSettings.FILE)
	file.set_value(SECTION, KEY, level)
	var error: Error = file.save(GameSettings.FILE)
	if error != OK:
		push_warning("Could not save %s: %s" % [GameSettings.FILE, error_string(error)])


## Goes on to the next level, from best down to fastest and around.
static func choose_next() -> void:
	set_level(posmod(get_level() - 1, NAMES.size()) as Level)


static func get_label() -> String:
	return NAMES[get_level()]


## Draws everything as the level says. The first screen calls it once.
static func apply() -> void:
	if _style == null:
		_style = load(STYLE)
		_full_finish = _style.finish.shader
		_full_grit = _style.grit
	_style.finish.shader = _full_finish if is_full() else QUICK_FINISH
	# Fighters read this when they are built. The scratches are worked out for every part, also for those that
	# others cover.
	_style.grit = _full_grit if is_full() else 0.0
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	SmallScreen.show_lines(tree.root, LINES[get_level()])
	tree.call_group(GROUP, &"follow_detail")
	show_extras()


## Shows or hides the snow and the like of all that is loaded. Whoever brings some calls it.
static func show_extras() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for extra: CanvasItem in tree.get_nodes_in_group(EXTRA_GROUP):
		extra.visible = get_level() != Level.LOWEST
