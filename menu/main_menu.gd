class_name MainMenu
extends Control
## The first screen: picks a mode. The mouse, the arrow keys and every controller work in it. Behind
## it is a quiet valley where a fight was lost long ago (ui/menu_scene.tscn).

const PRACTICE: String = "res://combat/combat_demo.tscn"
const CREATOR: String = "res://character_creator/character_creator.tscn"
const ONLINE: String = "res://multiplayer_template/main/main.tscn"
## The multiplayer template starts copies of the game with these, for a server or a lobby. Those
## have no use for this menu.
const ONLINE_ARGUMENTS: Array[String] = ["--mode", "--debug-menu", "--join-server"]

@onready var _best_of_five: Button = %BestOfFive
@onready var _free: Button = %Free
@onready var _survival: Button = %Survival
@onready var _practice: Button = %Practice
@onready var _creator: Button = %Creator
@onready var _settings: Button = %Settings
@onready var _whole_screen: Button = %WholeScreen
@onready var _home_screen: Control = %HomeScreen
@onready var _quit: Button = %Quit
@onready var _chains: HungChains = %Chains
@onready var _list: Control = %List
@onready var _settings_list: Control = %SettingsList
@onready var _near_mouse: MenuPlank = %NearMouse
@onready var _fullscreen: MenuPlank = %Fullscreen
@onready var _sync: MenuPlank = %Sync
@onready var _detail: MenuPlank = %Detail
@onready var _speed: MenuPlank = %Speed
@onready var _sound: MenuPlank = %Sound
@onready var _gore: MenuPlank = %Gore
@onready var _difficulty: MenuPlank = %Difficulty
@onready var _back: Button = %Back
@onready var _version: Label = %Version


func _ready() -> void:
	if _is_started_for_online():
		_go_to.call_deferred(ONLINE)
		return
	_version.text = "v" + ProjectSettings.get_setting("application/config/version")
	_best_of_five.pressed.connect(_fight.bind(5))
	_free.pressed.connect(_fight.bind(0))
	_survival.pressed.connect(_survive)
	_survival.disabled = not ResourceLoader.exists(VersusSetup.SURVIVAL)
	_practice.pressed.connect(_go_to.bind(PRACTICE))
	_creator.pressed.connect(_go_to.bind(CREATOR))
	_settings.pressed.connect(_open_settings)
	_near_mouse.pressed.connect(func() -> void: MouseAim.set_free(not MouseAim.is_free()))
	_fullscreen.pressed.connect(
		func() -> void: GameSettings.set_fullscreen(not GameSettings.is_fullscreen())
	)
	_sync.pressed.connect(func() -> void: GameSettings.set_synced(not GameSettings.is_synced()))
	_detail.pressed.connect(Detail.choose_next)
	_speed.pressed.connect(func() -> void: SpeedDisplay.set_shown(not SpeedDisplay.is_shown()))
	_gore.pressed.connect(Gore.choose_next)
	_sound.pressed.connect(Sounds.choose_next)
	_difficulty.pressed.connect(Difficulty.choose_next)
	for setting: MenuPlank in [
		_difficulty, _near_mouse, _fullscreen, _sync, _detail, _speed, _gore, _sound
	]:
		setting.pressed.connect(_show_settings)
	# A browser decides about this itself.
	_sync.visible = not OS.has_feature("web")
	_near_mouse.visible = not TouchScreen.is_main()
	_fullscreen.visible = TouchScreen.has_fullscreen()
	_whole_screen.visible = TouchScreen.needs_home_screen()
	_whole_screen.pressed.connect(func() -> void: _home_screen.visible = not _home_screen.visible)
	_back.pressed.connect(_close_settings)
	get_viewport().size_changed.connect(_show_settings)
	GameSettings.apply()
	Detail.apply()
	SpeedDisplay.apply()
	_show_settings()
	_quit.pressed.connect(get_tree().quit)
	_creator.disabled = not ResourceLoader.exists(CREATOR)
	_quit.visible = not OS.has_feature("web")
	_best_of_five.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if _settings_list.visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_close_settings()


func _open_settings() -> void:
	_list.hide()
	_home_screen.hide()
	_settings_list.show()
	_difficulty.grab_focus()
	_hang(_settings_list)


func _close_settings() -> void:
	_settings_list.hide()
	_list.show()
	_settings.grab_focus()
	_hang(_list)


## Ends the chains at the last plank.
func _hang(list: Control) -> void:
	_chains.size.y = list.position.y + list.get_combined_minimum_size().y - _chains.position.y
	_chains.queue_redraw()


func _show_settings() -> void:
	_near_mouse.note = "goes anywhere" if MouseAim.is_free() else "stays near the fighter"
	_fullscreen.note = "on" if GameSettings.is_fullscreen() else "off"
	_sync.note = "on" if GameSettings.is_synced() else "off"
	_detail.note = Detail.get_label()
	_speed.note = "on" if SpeedDisplay.is_shown() else "off"
	_gore.note = Gore.get_label()
	_sound.note = Sounds.get_label()
	_difficulty.note = Difficulty.get_label()


func _fight(best_of: int) -> void:
	VersusSetup.choose_versus(best_of)
	_go_to(VersusSetup.JOIN_SCREEN)


func _survive() -> void:
	VersusSetup.choose_survival()
	_go_to(VersusSetup.JOIN_SCREEN)


func _go_to(scene: String) -> void:
	get_tree().change_scene_to_file(scene)


func _is_started_for_online() -> bool:
	for argument: String in OS.get_cmdline_args():
		if argument.get_slice(" ", 0) in ONLINE_ARGUMENTS:
			return true
	if not OS.has_feature("web") or not OS.is_debug_build():
		return false
	# In a browser the template reads them from the address.
	var query: Variant = JavaScriptBridge.eval("window.location.search", true)
	return query is String and (query as String).contains("mode=")
