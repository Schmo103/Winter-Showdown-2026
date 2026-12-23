class_name PlayerDevice
extends Node
## Presses the [VirtualPad] of a fighter with what a player at this computer holds: mouse and
## keyboard, one gamepad, or whichever was used last. Put it under a [FighterController].
##
## Which button does what is in [ControlLayout].

enum Kind { ANY, MOUSE_AND_KEYBOARD, GAMEPAD }

## Turning the wheel counts once. It counts again after it was still for this long, in seconds.
const WHEEL_REST: float = 0.12
const WHEEL: Array[MouseButton] = [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
## How far a stick has to move before it counts as being used.
const STICK_IN_USE: float = 0.3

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
## The gamepad that was used last.
var _last_gamepad: int = 0
## Where the mouse is in the window.
var _pointer: Vector2 = Vector2.ZERO
var _stick_aim: StickAim = StickAim.new()
## What was pressed since the last tick, even if it was let go again.
var _taps: Dictionary[StringName, bool] = {}
## What was held when the fighter was handed back to the player. It counts once it was let go.
var _stale: Dictionary[StringName, bool] = {}
## A gamepad player clicks the stick once to run and goes on until they stop.
var _keeps_running: bool = false
## The keys and buttons of this player for each action, and how far a stick has to go for it.
var _events: Dictionary[StringName, Array] = {}
var _deadzones: Dictionary[StringName, float] = {}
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


## Returns whether the player aims with the mouse now, and not with a stick.
func aims_with_mouse() -> bool:
	return not _uses_gamepad


## Turns a fighter who aims with a stick to [param side], 1 for right and -1 for left.
func face(side: float) -> void:
	_stick_aim.face(side)


## Ignores what is held now until it is let go, so that the button that closed a menu does not
## also make the fighter jump.
func ignore_held() -> void:
	_taps.clear()
	for action: StringName in ControlLayout.FIGHTER_ACTIONS:
		if _read(action) > 0.0:
			_stale[action] = true


func _input(event: InputEvent) -> void:
	if not _is_mine(event):
		return
	if event is InputEventMouse:
		_pointer = (event as InputEventMouse).position
		_uses_gamepad = false
	elif event is InputEventJoypadButton or _is_stick_in_use(event):
		_uses_gamepad = true
		_last_gamepad = event.device


func _unhandled_input(event: InputEvent) -> void:
	# A stick or trigger sends an event for every bit it moves, so those are only read each tick.
	if not _is_mine(event) or event.is_echo() or event is InputEventJoypadMotion:
		return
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


func _physics_process(_delta: float) -> void:
	var pad: VirtualPad = _fighter.pad
	pad.next()
	if buttons_enabled:
		_press_buttons(pad)
	_taps.clear()
	_aim(pad)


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


func _aim(pad: VirtualPad) -> void:
	pad.has_aim = true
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
