class_name MenuSounds
extends RefCounted
## The buttons of every menu. They are found by themselves, so a new menu has its sounds already.

## A menu that opens marks one of its buttons itself. Only what follows a key, a stick or the mouse within this
## many milliseconds is heard.
const AFTER: int = 120
## Names of buttons that go back, and of those that have a sound of their own.
const BACK: Array[String] = ["Back", "Leave", "Cancel", "Close"]
const APART: int = 40

static var _last_moved: int = -APART
static var _last_pressed: int = -APART


static func listen_to(button: BaseButton) -> void:
	if button.has_meta(&"is_heard"):
		return
	button.set_meta(&"is_heard", true)
	button.focus_entered.connect(_on_looked_at.bind(button))
	button.mouse_entered.connect(_on_looked_at.bind(button))
	button.pressed.connect(_on_pressed.bind(button))
	button.gui_input.connect(_on_touched.bind(button))


static func on_paused(menu: Node) -> void:
	_last_moved = Time.get_ticks_msec()
	# At the end of a match nothing freezes.
	if Sounds.main != null and (menu.get(&"resume_button") as Button).visible:
		Sounds.main.tell(&"me_pause")


static func _on_looked_at(button: BaseButton) -> void:
	var now: int = Time.get_ticks_msec()
	if Sounds.main == null or button.disabled or now - _last_moved < APART or now - _last_pressed < AFTER:
		return
	_last_moved = now
	if now - Sounds.main.last_input < AFTER:
		Sounds.main.tell(&"me_move")


static func _on_pressed(button: BaseButton) -> void:
	_last_pressed = Time.get_ticks_msec()
	# The seats of the join screen tell by themselves what a finger did there.
	if Sounds.main == null or _is_on_seat(button):
		return
	var is_back: bool = BACK.any(func(word: String) -> bool: return String(button.name).begins_with(word))
	Sounds.main.tell(&"me_back" if is_back else &"me_ok")


## A button that is off does not say so itself.
static func _on_touched(event: InputEvent, button: BaseButton) -> void:
	if button.disabled and Sounds.main != null and event.is_pressed() and not event.is_echo():
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			Sounds.main.tell(&"me_no")
		elif event.is_action(&"ui_accept"):
			Sounds.main.tell(&"me_no")


static func _is_on_seat(button: BaseButton) -> bool:
	var node: Node = button.get_parent()
	while node != null:
		if Sounds.title_of(node) == &"SeatButtons":
			return true
		node = node.get_parent()
	return false
