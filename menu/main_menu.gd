class_name MainMenu
extends Control
## The first screen: picks a mode. The mouse, the arrow keys and every controller work in it.

const PRACTICE: String = "res://combat/combat_demo.tscn"
const CREATOR: String = "res://character_creator/character_creator.tscn"
const ONLINE: String = "res://multiplayer_template/main/main.tscn"
## The multiplayer template starts copies of the game with these, for a server or a lobby. Those
## have no use for this menu.
const ONLINE_ARGUMENTS: Array[String] = ["--mode", "--debug-menu", "--join-server"]

@onready var _best_of_five: Button = $Center/List/BestOfFive
@onready var _free: Button = $Center/List/Free
@onready var _survival: Button = $Center/List/Survival
@onready var _practice: Button = $Center/List/Practice
@onready var _creator: Button = $Center/List/Creator
@onready var _online: Button = $Center/List/Online
@onready var _near_mouse: CheckButton = $Center/List/NearMouse
@onready var _quit: Button = $Center/List/Quit


func _ready() -> void:
	if _is_started_for_online():
		_go_to.call_deferred(ONLINE)
		return
	_best_of_five.pressed.connect(_fight.bind(5))
	_free.pressed.connect(_fight.bind(0))
	_survival.pressed.connect(_survive)
	_survival.disabled = not ResourceLoader.exists(VersusSetup.SURVIVAL)
	_practice.pressed.connect(_go_to.bind(PRACTICE))
	_creator.pressed.connect(_go_to.bind(CREATOR))
	_online.pressed.connect(_go_to.bind(ONLINE))
	_near_mouse.button_pressed = not MouseAim.is_free()
	_near_mouse.toggled.connect(func(on: bool) -> void: MouseAim.set_free(not on))
	_quit.pressed.connect(get_tree().quit)
	_creator.disabled = not ResourceLoader.exists(CREATOR)
	_quit.visible = not OS.has_feature("web")
	_best_of_five.grab_focus()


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
