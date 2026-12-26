class_name GameSettings
extends RefCounted
## What the player chose about the window, kept for the next time. How the mouse aims is kept by
## [MouseAim].

const FILE: String = "user://settings.cfg"
const SECTION: String = "window"
const FULLSCREEN: String = "is_fullscreen"
const SYNC: String = "is_synced"


static func is_fullscreen() -> bool:
	return DisplayServer.window_get_mode() in [
		DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	]


static func set_fullscreen(on: bool) -> void:
	_show_fullscreen(on)
	_save(FULLSCREEN, on)


static func is_synced() -> bool:
	return DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED


static func set_synced(on: bool) -> void:
	_sync(on)
	_save(SYNC, on)


## Brings back what was chosen last time. A browser only allows fullscreen after a click, and
## decides about the sync itself. On a phone or tablet the bar of the browser takes too much room,
## so there the next touch makes it fullscreen, unless the player turned that off.
static func apply() -> void:
	if OS.has_feature("web"):
		if TouchScreen.is_main() and not TouchScreen.is_apple() and _is_wanted_fullscreen():
			JavaScriptBridge.eval("fillsScreenAtTouch = true", true)
		return
	var file: ConfigFile = ConfigFile.new()
	if file.load(FILE) != OK:
		return
	if file.has_section_key(SECTION, FULLSCREEN):
		_show_fullscreen(file.get_value(SECTION, FULLSCREEN) == true)
	if file.has_section_key(SECTION, SYNC):
		_sync(file.get_value(SECTION, SYNC) == true)


static func _is_wanted_fullscreen() -> bool:
	var file: ConfigFile = ConfigFile.new()
	return file.load(FILE) != OK or file.get_value(SECTION, FULLSCREEN, true) == true


static func _show_fullscreen(on: bool) -> void:
	if on != is_fullscreen():
		DisplayServer.window_set_mode(
			DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED
		)


static func _sync(on: bool) -> void:
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if on else DisplayServer.VSYNC_DISABLED
	)


static func _save(key: String, value: bool) -> void:
	var file: ConfigFile = ConfigFile.new()
	file.load(FILE)
	file.set_value(SECTION, key, value)
	var error: Error = file.save(FILE)
	if error != OK:
		push_warning("Could not save %s: %s" % [FILE, error_string(error)])
