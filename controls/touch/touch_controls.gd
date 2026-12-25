class_name TouchControls
extends Control
## The buttons on the screen of a phone or a tablet: a stick for the left thumb, and for the right one a sword
## to strike with, a shield, and the moves.
##
## Where a thumb touches the sword or the shield is how high the fighter aims. The [PlayerDevice] that shows
## them reads what is held each tick.

## A button was touched. It counts even if it is let go of before the next tick.
signal pressed(action: StringName)
## The thumb is at another height, from -1 for the head to 1 for the legs.
signal aimed(height: float)

const Icon := TouchIcons.Icon
## Above everything else that shows in a fight.
const LAYER: int = 2
## How high a part of a button is, in points, at most as a share of the height of the screen, and how much
## bigger on a tablet, which starts at this many points.
const PART: float = 52.0
const MOST_PART: float = 0.132
const TABLET: float = 600.0
const TABLET_GROWTH: float = 1.25
## How wide the sword and the shield and the other buttons are, as shares of that height.
const SWORD_WIDE: float = 1.3
const SHIELD_WIDE: float = 1.2
const OTHER_WIDE: float = 1.12
const GAP: float = 0.1
const MARGIN: float = 14.0
## A touch beside a button counts for the nearest one up to this far away, in points.
const SPARE: float = 14.0
## The stick can start anywhere to the left of and below these shares of the screen.
const STICK_AREA: Vector2 = Vector2(0.46, 0.34)
const STICK_HOME: Vector2 = Vector2(92.0, 96.0)
const PAUSE_SIZE: float = 40.0
const ROWS: int = 5

## What a finger holds: a button, or the stick if that is null.
var _fingers: Dictionary[int, TouchButton] = {}
var _stick: TouchStick = TouchStick.new()
var _overhead: TouchButton = TouchButton.new(ControlLayout.OVERHEAD, Icon.OVERHEAD, ["over"])
var _thrust: TouchButton = TouchButton.new(ControlLayout.THRUST, Icon.THRUST, ["head", "body", "legs"])
var _underhand: TouchButton = TouchButton.new(ControlLayout.UNDERHAND, Icon.UNDERHAND, ["under"])
var _kick: TouchButton = TouchButton.new(ControlLayout.KICK, Icon.KICK, ["kick"])
var _guard: TouchButton = TouchButton.new(ControlLayout.GUARD, Icon.BLOCK, ["high", "mid", "low"], true)
var _jump: TouchButton = TouchButton.new(ControlLayout.JUMP, Icon.JUMP, ["jump"])
var _throw: TouchButton = TouchButton.new(ControlLayout.THROW, Icon.THROW, ["throw"])
var _lock: TouchButton = TouchButton.new(ControlLayout.LOCK, Icon.LOCK, ["lock on"])
var _dash: TouchButton = TouchButton.new(ControlLayout.DASH, Icon.DASH, ["dash"])
var _roll: TouchButton = TouchButton.new(ControlLayout.ROLL, Icon.ROLL, ["roll"])
var _pause: TouchButton = TouchButton.new(ControlLayout.PAUSE, Icon.PAUSE, [""])
var _buttons: Array[TouchButton] = [
	_overhead, _thrust, _underhand, _kick, _guard, _jump, _throw, _lock, _dash, _roll, _pause
]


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
	var part: float = _find_part(line.get_viewport_rect().size, point)
	var margin: float = MARGIN * point
	line.offset_left = (STICK_HOME.x + TouchStick.RUNS_AT) * point + margin * 2.0
	line.offset_right = -part * (SWORD_WIDE + SHIELD_WIDE + OTHER_WIDE + GAP * 2.0) - margin * 2.0
	line.alignment = HORIZONTAL_ALIGNMENT_CENTER


## Returns how high a part of a button is on a screen of [param screen], where a point is [param point].
static func _find_part(screen: Vector2, point: float) -> float:
	var wanted: float = PART * point
	if minf(screen.x, screen.y) >= TABLET * point:
		wanted *= TABLET_GROWTH
	return minf(wanted, screen.y * MOST_PART)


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
		if button != null and button.action == action:
			return 1.0
	return 0.0


## Forgets all fingers. Those that still touch the screen count again once they come back.
func let_go() -> void:
	_fingers.clear()
	_stick.let_go()
	for button: TouchButton in _buttons:
		button.held = -1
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
		_fingers[finger] = button
		_hold(button, button.find_part(place))
		_press(button.action)
	elif not _fingers.values().has(null) and _is_for_stick(place):
		_fingers[finger] = null
		_stick.grab(place)


func _move(finger: int, place: Vector2) -> void:
	if not _fingers.has(finger):
		return
	var button: TouchButton = _fingers[finger]
	if button == null:
		_stick.move(place)
	elif button.slides and button.find_part(place) != button.held:
		_hold(button, button.find_part(place))


func _lift(finger: int) -> void:
	if not _fingers.has(finger):
		return
	var button: TouchButton = _fingers[finger]
	_fingers.erase(finger)
	if button == null:
		_stick.let_go()
	elif not _fingers.values().has(button):
		button.held = -1
		queue_redraw()


func _hold(button: TouchButton, part: int) -> void:
	button.held = part
	if button.words.size() > 1:
		aimed.emit(part - 1.0)
	queue_redraw()


func _press(action: StringName) -> void:
	pressed.emit(action)
	if action == ControlLayout.PAUSE:
		# It belongs to no fighter. Whoever listens for the key gets it.
		var event: InputEventAction = InputEventAction.new()
		event.action = action
		event.pressed = true
		Input.parse_input_event(event)
		let_go()


func _is_for_stick(place: Vector2) -> bool:
	return place.x <= size.x * STICK_AREA.x and place.y >= size.y * STICK_AREA.y


## Returns the button at [param place] or the nearest one beside it.
func _find_button(place: Vector2) -> TouchButton:
	var best: TouchButton = null
	var nearest: float = SPARE * _stick.point
	for button: TouchButton in _buttons:
		var away: float = button.distance_to(place)
		if away <= nearest:
			nearest = away
			best = button
	return best


## Puts everything where the thumbs are, as big on a phone as on a tablet.
func _place() -> void:
	let_go()
	var point: float = TouchScreen.get_point(get_viewport())
	var part: float = _find_part(size, point)
	var margin: float = MARGIN * point
	var gap: float = part * GAP
	_stick.point = point
	_stick.home = Vector2(STICK_HOME.x * point + margin, size.y - STICK_HOME.y * point)
	var right: float = size.x - margin
	var top: float = size.y - margin - part * ROWS - gap * 2.0
	right = _place_column(right, top, part, SWORD_WIDE, [_overhead, _thrust, _underhand])
	right = _place_column(right, top, part, SHIELD_WIDE, [_kick, _guard, _jump])
	_place_column(right, top, part, OTHER_WIDE, [_throw, _lock])
	_place_column(right, top + part * 3.0 + gap, part, OTHER_WIDE, [_dash, _roll])
	var pause: Vector2 = Vector2.ONE * PAUSE_SIZE * point
	# Above the one that is used least.
	_pause.place = Rect2(Vector2(right - part * OTHER_WIDE, top - margin - pause.y), pause)
	queue_redraw()


## Puts [param column] below each other with its right edge at [param right]. Returns where the next one ends.
func _place_column(
	right: float, top: float, part: float, wide: float, column: Array[TouchButton]
) -> float:
	var width: float = part * wide
	for button: TouchButton in column:
		var high: float = part * button.words.size()
		button.place = Rect2(right - width, top, width, high)
		top += high + part * GAP
	return right - width - part * GAP


func _draw() -> void:
	for button: TouchButton in _buttons:
		button.draw(self)
