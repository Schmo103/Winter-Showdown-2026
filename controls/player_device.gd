class_name PlayerDevice
extends Node
## Presses the [VirtualPad] of a fighter with what a player at this computer holds: mouse and
## keyboard, one gamepad, the buttons on a touch screen, or whichever was used last. Put it under a [FighterController].
##
## Which button does what is in [ControlLayout].

## Menus that need the mouse while the game goes on are in this group. It is theirs while they show.
const MENU_GROUP: StringName = &"mouse_menus"
## Changes between the mouse that stays near the fighter and the free one.
const FREE_MOUSE_KEY: Key = KEY_M

enum Kind { ANY, MOUSE_AND_KEYBOARD, GAMEPAD, TOUCH }

## Turning the wheel counts once. It counts again after it was still for this long, in seconds.
const WHEEL_REST: float = 0.12
const WHEEL: Array[MouseButton] = [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
## How far a stick has to move before it counts as being used.
const STICK_IN_USE: float = 0.3

## The run key with a direction dashes if it is let go of within this time, in seconds.
const DASH_TAP: float = 0.2
## Down on the touch stick crouches after this time, in seconds. Before that it can still become a roll or a
## drop through a platform.
const CROUCHES_AFTER: float = 0.22

@export var kind: Kind = Kind.ANY:
	set(value):
		kind = value
		_events.clear()
## Which gamepad, if [member kind] is one.
@export var gamepad: int = 0
@export var body: FighterBody
## When false, the player still aims, but no button does anything.
@export var buttons_enabled: bool = true

var _uses_gamepad: bool = false
var _uses_touch: bool = false
## The buttons on the screen, if this player can use them.
var _touch: TouchControls
var _touch_aim: TouchAim = TouchAim.new()
## For how long down has been held on the touch stick.
var _down_for: float = 0.0
## The gamepad that was used last.
var _last_gamepad: int = 0
## Where the mouse is in the window.
var _pointer: Vector2 = Vector2.ZERO
var _stick_aim: StickAim = StickAim.new()
var _mouse_aim: MouseAim = MouseAim.new()
## True while the mouse moves nothing but the aim of this player.
var _holds_mouse: bool = false
var _has_focus: bool = true
## What was pressed since the last tick, even if it was let go again.
var _taps: Dictionary[StringName, bool] = {}
## What was held when the fighter was handed back to the player. It counts once it was let go.
var _stale: Dictionary[StringName, bool] = {}
## A gamepad player clicks the stick once to run and goes on until they stop.
var _keeps_running: bool = false
## The keys and buttons of this player for each action, and how far a stick has to go for it.
var _events: Dictionary[StringName, Array] = {}
var _deadzones: Dictionary[StringName, float] = {}
## For how long the run key has been held, or below 0.
var _run_held: float = -1.0
var _wheel_button: MouseButton = MOUSE_BUTTON_NONE
var _wheel_time: float = -WHEEL_REST

@onready var _fighter: FighterController = get_parent() as FighterController


func _enter_tree() -> void:
	# Before the addon gives the actions its own defaults.
	ControlLayout.add_to_input_map()


func _ready() -> void:
	# Before the fighter reads its pad.
	process_physics_priority = -10
	_pointer = get_viewport().get_mouse_position()
	_uses_gamepad = kind == Kind.GAMEPAD
	_last_gamepad = gamepad
	if kind == Kind.TOUCH or kind == Kind.ANY and TouchScreen.is_main():
		_uses_touch = true
		_add_touch_controls()


func _add_touch_controls() -> void:
	_touch = TouchControls.new()
	_touch.pressed.connect(func(action: StringName) -> void: _taps[action] = true)
	_touch.aimed.connect(func(height: float) -> void: _touch_aim.height = height)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = TouchControls.LAYER
	layer.add_child(_touch)
	add_child(layer)


## Returns whether the player aims with the mouse now, and not with a stick.
func aims_with_mouse() -> bool:
	return not _uses_gamepad and not _uses_touch


## Returns whether the player uses the buttons on the screen now.
func is_touch() -> bool:
	return _uses_touch


## Returns what does what on this player's device, for a [PromptLine].
func get_help() -> String:
	if _uses_touch:
		return ControlLayout.TOUCH_HELP
	return ControlLayout.GAMEPAD_HELP if kind == Kind.GAMEPAD else ControlLayout.KEYBOARD_HELP


## Returns whether the player aims with a cursor that goes anywhere on the screen.
func has_free_cursor() -> bool:
	return aims_with_mouse() and not _keeps_mouse_near()


## Turns a fighter who does not aim with a free cursor to [param side], 1 for right and -1 for left.
func face(side: float) -> void:
	_stick_aim.face(side)
	_mouse_aim.face(side)
	_touch_aim.face(side)


## Ignores what is held now until it is let go, so that the button that closed a menu does not
## also make the fighter jump.
func ignore_held() -> void:
	_taps.clear()
	for action: StringName in ControlLayout.FIGHTER_ACTIONS:
		if _read(action) > 0.0:
			_stale[action] = true


func _exit_tree() -> void:
	_hold_mouse(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_has_focus = false
		_hold_mouse(false)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_has_focus = true


func _process(_delta: float) -> void:
	if _touch != null:
		_touch.visible = _uses_touch and not _is_menu_open()
	if kind != Kind.GAMEPAD and not _uses_touch:
		_hold_mouse(_has_focus and _keeps_mouse_near() and not _is_menu_open())


func _keeps_mouse_near() -> bool:
	return body != null and not MouseAim.is_free()


func _is_menu_open() -> bool:
	return get_tree().get_nodes_in_group(MENU_GROUP).any(
		func(menu: Node) -> bool: return (menu as CanvasItem).is_visible_in_tree()
	)


## Takes the mouse for the aim, or gives it back. A menu can have shown it in the meantime.
func _hold_mouse(on: bool) -> void:
	if on and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif _holds_mouse and not on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_holds_mouse = on


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and _touch != null:
		_uses_touch = true
		_uses_gamepad = false
		_hold_mouse(false)
	if not _is_mine(event):
		return
	if event is InputEventMouseMotion and _holds_mouse:
		_mouse_aim.move((event as InputEventMouseMotion).screen_relative)
		_uses_gamepad = false
		_uses_touch = false
		return
	if event is InputEventMouse:
		_pointer = (event as InputEventMouse).position
		_uses_gamepad = false
		_uses_touch = false
	elif event is InputEventKey:
		_uses_touch = false
	elif event is InputEventJoypadButton or _is_stick_in_use(event):
		_uses_gamepad = true
		_uses_touch = false
		_last_gamepad = event.device


func _unhandled_input(event: InputEvent) -> void:
	# A stick or trigger sends an event for every bit it moves, so those are only read each tick.
	if not _is_mine(event) or event.is_echo() or event is InputEventJoypadMotion:
		return
	var key: InputEventKey = event as InputEventKey
	if key != null and key.pressed and key.physical_keycode == FREE_MOUSE_KEY:
		MouseAim.set_free(not MouseAim.is_free())
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.button_index in WHEEL:
		if not button.pressed or not _starts_turning(button.button_index):
			return
	for action: StringName in ControlLayout.FIGHTER_ACTIONS:
		if not event.is_action_pressed(action):
			continue
		_taps[action] = true
		if action == ControlLayout.RUN and event is InputEventJoypadButton:
			_keeps_running = not _keeps_running


func _physics_process(delta: float) -> void:
	var pad: VirtualPad = _fighter.pad
	pad.next()
	if buttons_enabled:
		_press_buttons(pad)
		if _uses_touch:
			_read_crouch(pad, delta)
		elif not _uses_gamepad:
			_read_dash(pad, delta)
	_taps.clear()
	_aim(pad, delta)


func _press_buttons(pad: VirtualPad) -> void:
	for action: StringName in ControlLayout.FIGHTER_ACTIONS:
		var strength: float = _read(action)
		if strength <= 0.0:
			_stale.erase(action)
		elif not _stale.has(action):
			pad.press(action, strength)
		if _taps.has(action):
			pad.tap(action)
	if not _uses_gamepad:
		_keeps_running = false
		return
	var is_steering: bool = (
		pad.is_pressed(ControlLayout.MOVE_LEFT) or pad.is_pressed(ControlLayout.MOVE_RIGHT)
	)
	_keeps_running = _keeps_running and (is_steering or _taps.has(ControlLayout.RUN))
	if _keeps_running:
		pad.press(ControlLayout.RUN)


## Holding the run key runs. A quick tap of it with a direction dashes that way.
func _read_dash(pad: VirtualPad, delta: float) -> void:
	if pad.is_just_pressed(ControlLayout.RUN):
		_run_held = 0.0
	if _run_held < 0.0:
		return
	_run_held += delta
	if _read(ControlLayout.RUN) > 0.0:
		return
	var is_steering: bool = (
		pad.is_pressed(ControlLayout.MOVE_LEFT) != pad.is_pressed(ControlLayout.MOVE_RIGHT)
	)
	if is_steering and _run_held <= DASH_TAP:
		pad.tap(ControlLayout.DASH)
	_run_held = -1.0


## Down on the touch stick also crouches, or slides in a run, as there is no button for it.
func _read_crouch(pad: VirtualPad, delta: float) -> void:
	var is_down: bool = pad.is_pressed(ControlLayout.MOVE_DOWN) and _fighter.is_on_floor()
	_down_for = _down_for + delta if is_down else 0.0
	if _down_for >= CROUCHES_AFTER and not _fighter.is_climbing():
		pad.press(ControlLayout.CROUCH)


func _aim(pad: VirtualPad, delta: float) -> void:
	pad.has_aim = true
	if _uses_touch and body != null:
		pad.aim = _touch_aim.step(_fighter, body)
		return
	if not _uses_gamepad and _keeps_mouse_near():
		pad.aim = _mouse_aim.step(_fighter, body, delta)
		return
	if not _uses_gamepad:
		pad.aim = _fighter.get_canvas_transform().affine_inverse() * _pointer
		return
	var stick: Vector2 = Vector2(
		Input.get_joy_axis(_last_gamepad, JOY_AXIS_RIGHT_X),
		Input.get_joy_axis(_last_gamepad, JOY_AXIS_RIGHT_Y)
	)
	pad.aim = _stick_aim.find(_fighter, body, stick)


## Returns how far [param action] is pressed on this player's device, from 0 to 1.
func _read(action: StringName) -> float:
	if _uses_touch:
		return _touch.get_strength(action)
	if kind == Kind.ANY:
		return Input.get_action_strength(action)
	if not _events.has(action):
		_events[action] = InputMap.action_get_events(action).filter(_is_of_kind)
		_deadzones[action] = InputMap.action_get_deadzone(action)
	var most: float = 0.0
	for event: InputEvent in _events[action]:
		most = maxf(most, _read_event(event, _deadzones[action]))
	return most


func _read_event(event: InputEvent, deadzone: float) -> float:
	if event is InputEventKey:
		var key: InputEventKey = event as InputEventKey
		if key.physical_keycode != KEY_NONE:
			return float(Input.is_physical_key_pressed(key.physical_keycode))
		return float(Input.is_key_pressed(key.keycode))
	if event is InputEventMouseButton:
		return float(Input.is_mouse_button_pressed((event as InputEventMouseButton).button_index))
	if event is InputEventJoypadButton:
		var button: JoyButton = (event as InputEventJoypadButton).button_index
		return float(Input.is_joy_button_pressed(gamepad, button))
	if event is InputEventJoypadMotion:
		var stick: InputEventJoypadMotion = event as InputEventJoypadMotion
		var pushed: float = Input.get_joy_axis(gamepad, stick.axis) * signf(stick.axis_value)
		return clampf(inverse_lerp(deadzone, 1.0, pushed), 0.0, 1.0)
	return 0.0


func _is_mine(event: InputEvent) -> bool:
	if kind == Kind.TOUCH or event is InputEventScreenTouch or event is InputEventScreenDrag:
		return false
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		# A finger that Godot also reports as a mouse, for the menus.
		return false
	return kind == Kind.ANY or _is_of_kind(event) and (
		kind == Kind.MOUSE_AND_KEYBOARD or event.device == gamepad
	)


func _is_of_kind(event: InputEvent) -> bool:
	var is_from_gamepad: bool = event is InputEventJoypadButton or event is InputEventJoypadMotion
	return is_from_gamepad == (kind == Kind.GAMEPAD)


func _is_stick_in_use(event: InputEvent) -> bool:
	var stick: InputEventJoypadMotion = event as InputEventJoypadMotion
	return stick != null and absf(stick.axis_value) >= STICK_IN_USE


## A flick of the wheel, and even more of two fingers on a trackpad, comes as many small steps.
func _starts_turning(button: MouseButton) -> bool:
	var now: float = float(Engine.get_physics_frames()) / Engine.physics_ticks_per_second
	var is_new: bool = button != _wheel_button or now - _wheel_time > WHEEL_REST
	_wheel_button = button
	_wheel_time = now
	return is_new
