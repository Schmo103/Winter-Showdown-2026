class_name TouchControls
extends Control
## The buttons on the screen of a phone or a tablet: a stick for the left thumb, and round ones for the right.
## What is used most is the biggest and nearest to the thumb, the rest lies around it.
##
## Sliding up always means high and sliding down low: a flick on the sword stabs at the head or the legs, one on
## the heavy blows picks the overhead or the underhand, and the shield follows the thumb. The [PlayerDevice] that
## shows them reads what is held each tick.

## A button was touched. It counts even if it is let go of before the next tick.
signal pressed(action: StringName)
## The thumb is at another height, from -1 for the head to 1 for the legs.
signal aimed(height: float)

const Icon := TouchIcons.Icon
## Above everything else that shows in a fight.
const LAYER: int = 2
## The buttons are as big as they are given below on a screen this many points high, and smaller on a lower one.
const FULL_HEIGHT: float = 390.0
## A tablet starts at this many points, and its buttons are that much bigger.
const TABLET: float = 600.0
const TABLET_GROWTH: float = 1.25
## How much of the right side is theirs, in points.
const WIDTH: float = 268.0
const MARGIN: float = 14.0
const PAUSE_ROOM: float = 68.0
## A touch beside a button counts for the nearest one up to this far away, in points.
const SPARE: float = 18.0
## How far a thumb slides until that means up or down, in points, and how far it goes on before the middle
## comes along.
const SLIDES_AT: float = 12.0
const FOLLOWS_AT: float = 24.0
## How long a blow waits for the thumb to slide, and how long a short tap can be seen, in milliseconds.
const PATIENCE: int = 130
const GLOW: int = 150
## The stick can start anywhere to the left of and below these shares of the screen.
const STICK_AREA: Vector2 = Vector2(0.46, 0.34)
const STICK_HOME: Vector2 = Vector2(92.0, 96.0)

## What a finger holds: a button, or the stick if that is null.
var _fingers: Dictionary[int, TouchButton] = {}
var _stick: TouchStick = TouchStick.new()
## True while a button may still be frozen.
var _glows: bool = false
var _stab: TouchButton = TouchButton.new(
	ControlLayout.THRUST, Icon.THRUST, ["head", "legs"], TouchButton.Slide.FLICK
)
## Its upper half is the overhead and its lower half the underhand, unless the thumb slides.
var _heavy: TouchButton = TouchButton.new(
	ControlLayout.OVERHEAD, Icon.HEAVY, ["", "", "heavy"], TouchButton.Slide.FLICK
)
var _guard: TouchButton = TouchButton.new(
	ControlLayout.GUARD, Icon.BLOCK, ["high", "low"], TouchButton.Slide.FOLLOW
)
var _kick: TouchButton = TouchButton.new(ControlLayout.KICK, Icon.KICK, ["kick"])
var _jump: TouchButton = TouchButton.new(ControlLayout.JUMP, Icon.JUMP, ["jump"])
var _roll: TouchButton = TouchButton.new(ControlLayout.ROLL, Icon.ROLL, ["roll"])
var _dash: TouchButton = TouchButton.new(ControlLayout.DASH, Icon.DASH, ["dash"])
var _lock: TouchButton = TouchButton.new(ControlLayout.LOCK, Icon.LOCK, ["lock"])
var _pause: TouchButton = TouchButton.new(ControlLayout.PAUSE, Icon.PAUSE, [""])
## Where the middle of each is, from the lower right corner and for the pause from the upper right one, and its
## radius, in points.
var _places: Dictionary[TouchButton, Vector3] = {
	_stab: Vector3(72.0, 78.0, 48.0),
	_heavy: Vector3(62.0, 178.0, 40.0),
	_guard: Vector3(154.0, 144.0, 40.0),
	_jump: Vector3(163.0, 54.0, 32.0),
	_roll: Vector3(228.0, 98.0, 29.0),
	_dash: Vector3(234.0, 34.0, 29.0),
	_kick: Vector3(136.0, 224.0, 31.0),
	_lock: Vector3(204.0, 204.0, 24.0),
	_pause: Vector3(38.0, 38.0, 22.0),
}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_stick.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_stick)


func _ready() -> void:
	resized.connect(_place)
	visibility_changed.connect(let_go)
	_place()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		# Whoever stopped the game has something else to show.
		hide()


## Moves [param line], which hangs at the bottom of the screen, between the stick and the buttons.
static func fit_between(line: PromptLine) -> void:
	var point: float = TouchScreen.get_point(line.get_viewport())
	var unit: float = _find_unit(line.get_viewport_rect().size, point)
	var margin: float = MARGIN * point
	line.offset_left = (STICK_HOME.x + TouchStick.RUNS_AT) * point + margin * 2.0
	line.offset_right = -WIDTH * unit - margin
	line.alignment = HORIZONTAL_ALIGNMENT_CENTER


## Ends [param row], which reaches across the top of the screen, before the pause button.
static func make_room_for_pause(row: Control) -> void:
	var point: float = TouchScreen.get_point(row.get_viewport())
	row.offset_right = -PAUSE_ROOM * _find_unit(row.get_viewport_rect().size, point)


## Returns how big a point of the buttons is on a screen of [param screen], where a point is [param point].
static func _find_unit(screen: Vector2, point: float) -> float:
	if minf(screen.x, screen.y) >= TABLET * point:
		return point * TABLET_GROWTH
	return minf(point, screen.y / FULL_HEIGHT)


## Returns how far [param action] is pressed, from 0 to 1.
func get_strength(action: StringName) -> float:
	match action:
		ControlLayout.MOVE_LEFT:
			return maxf(-_stick.push.x, 0.0)
		ControlLayout.MOVE_RIGHT:
			return maxf(_stick.push.x, 0.0)
		ControlLayout.CLIMB_UP:
			return maxf(-_stick.push.y, 0.0)
		ControlLayout.MOVE_DOWN:
			return maxf(_stick.push.y, 0.0)
		ControlLayout.RUN:
			return float(_stick.runs)
		ControlLayout.CLIMB_LEAVE:
			action = ControlLayout.JUMP
	for button: TouchButton in _fingers.values():
		if button != null and button.doing == action:
			return 1.0
	return 0.0


## Forgets all fingers. Those that still touch the screen count again once they come back.
func let_go() -> void:
	_fingers.clear()
	_stick.let_go()
	for button: TouchButton in _places:
		button.is_held = false
		button.doing = &""
	queue_redraw()


## Strikes in the middle if the thumb does not slide.
func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_msec()
	for button: TouchButton in _fingers.values():
		if button != null and button.doing == &"" and now - button.since >= PATIENCE:
			_decide(button)
	if _glows:
		_glows = _places.keys().any(func(button: TouchButton) -> bool: return button.is_lit())
		queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var drag: InputEventScreenDrag = event as InputEventScreenDrag
	if drag != null:
		_move(drag.index, drag.position)
		return
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if touch == null:
		return
	_lift(touch.index)
	if touch.pressed and not touch.canceled:
		_touch(touch.index, touch.position)


func _touch(finger: int, place: Vector2) -> void:
	var button: TouchButton = _find_button(place)
	if button != null:
		if button.is_held:
			return
		_fingers[finger] = button
		button.is_held = true
		button.from = place
		button.since = Time.get_ticks_msec()
		button.height = 0
		button.glows_until = button.since + GLOW
		_glows = true
		if button.slide != TouchButton.Slide.FLICK:
			_decide(button)
		queue_redraw()
	elif not _fingers.values().has(null) and _is_for_stick(place):
		_fingers[finger] = null
		_stick.grab(place)


func _move(finger: int, place: Vector2) -> void:
	if not _fingers.has(finger):
		return
	var button: TouchButton = _fingers[finger]
	if button == null:
		_stick.move(place)
		return
	var slid: float = (place.y - button.from.y) / _stick.point
	var height: int = int(signf(slid)) if absf(slid) >= SLIDES_AT else 0
	if button.slide == TouchButton.Slide.FLICK and button.doing == &"" and height != 0:
		button.height = height
		_decide(button)
	elif button.slide == TouchButton.Slide.FOLLOW:
		if absf(slid) > FOLLOWS_AT:
			# So that the way back is always the same short one.
			button.from.y = place.y - signf(slid) * FOLLOWS_AT * _stick.point
		if height != button.height:
			button.height = height
			aimed.emit(height)
			queue_redraw()


func _lift(finger: int) -> void:
	if not _fingers.has(finger):
		return
	var button: TouchButton = _fingers[finger]
	if button == null:
		_stick.let_go()
	elif button.doing == &"":
		_decide(button)
	_fingers.erase(finger)
	if button != null:
		button.is_held = false
		button.doing = &""
		queue_redraw()


## Does what the thumb chose on [param button].
func _decide(button: TouchButton) -> void:
	button.doing = button.action
	if button == _heavy:
		if button.height == 0:
			button.height = -1 if button.from.y < button.middle.y else 1
		if button.height > 0:
			button.doing = ControlLayout.UNDERHAND
	elif button.slide != TouchButton.Slide.NONE:
		aimed.emit(button.height)
	button.glows_until = Time.get_ticks_msec() + GLOW
	queue_redraw()
	pressed.emit(button.doing)
	if button == _pause:
		_stop_game()


## Pausing belongs to no fighter. Whoever listens for the key gets it.
func _stop_game() -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = ControlLayout.PAUSE
	event.pressed = true
	Input.parse_input_event(event)
	let_go()


func _is_for_stick(place: Vector2) -> bool:
	return place.x <= size.x * STICK_AREA.x and place.y >= size.y * STICK_AREA.y


## Returns the button at [param place] or the nearest one beside it.
func _find_button(place: Vector2) -> TouchButton:
	var best: TouchButton = null
	var nearest: float = SPARE * _stick.point
	for button: TouchButton in _places:
		var away: float = button.distance_to(place)
		if away <= nearest:
			nearest = away
			best = button
	return best


## Puts everything where the thumbs are, as big on a phone as on a tablet.
func _place() -> void:
	let_go()
	var point: float = TouchScreen.get_point(get_viewport())
	var unit: float = _find_unit(size, point)
	_stick.point = point
	_stick.home = Vector2(STICK_HOME.x * point + MARGIN * point, size.y - STICK_HOME.y * point)
	for button: TouchButton in _places:
		var place: Vector3 = _places[button] * unit
		button.middle = Vector2(size.x - place.x, place.y if button == _pause else size.y - place.y)
		button.radius = place.z
		button.point = unit
	queue_redraw()


func _draw() -> void:
	for button: TouchButton in _places:
		button.draw(self)
