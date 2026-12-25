class_name ControlLayout
extends RefCounted
## Every key and button of a fighter in one place. An action that is in the Input Map of the
## Project Settings keeps what is set there.
##
## The right thumb aims, so on a gamepad everything needed while aiming is on the triggers and
## bumpers.

const MOVE_LEFT: StringName = &"move_left"
const MOVE_RIGHT: StringName = &"move_right"
const MOVE_DOWN: StringName = &"move_down"
const CLIMB_UP: StringName = &"climb_up"
const CLIMB_LEAVE: StringName = &"climb_leave"
const JUMP: StringName = &"jump"
const RUN: StringName = &"run"
const CROUCH: StringName = &"crouch"
const ROLL: StringName = &"roll"
const DASH: StringName = &"dash"
const THRUST: StringName = &"attack"
const OVERHEAD: StringName = &"heavy_attack"
const UNDERHAND: StringName = &"underhand"
const GUARD: StringName = &"guard"
const KICK: StringName = &"kick"
const THROW: StringName = &"throw"
## Lets go of the opponent the fighter faces, or locks on to one.
const LOCK: StringName = &"lock_on"
## Opens the pause menu. It belongs to no fighter.
const PAUSE: StringName = &"pause"

const ANY_GAMEPAD: int = -1
const FIGHTER_ACTIONS: Array[StringName] = [
	MOVE_LEFT, MOVE_RIGHT, MOVE_DOWN, CLIMB_UP, CLIMB_LEAVE, JUMP, RUN, CROUCH, ROLL, DASH,
	THRUST, OVERHEAD, UNDERHAND, GUARD, KICK, THROW, LOCK,
]
const GAMEPAD_HELP: String = (
	"(LS) move, up climbs, down drops   (Click LS) run   (RS) aim high, mid or low   (Click RS) crouch"
	+ "\n(RT) thrust   (RB) overhead   (LB) underhand   (LT) block   (X) kick"
	+ "\n(A) jump   (B) roll   (Y) dash   (D-pad up) throw   (Back) lock on or let go   (Start) pause"
)
const KEYBOARD_HELP: String = (
	"[A] [D] move   [W] climb   [S] drop   [Shift] run, tap it to dash   [Mouse] aim high, mid or low"
	+ "\n[Left click] thrust   [Scroll up] or [R] overhead   [Scroll down] or [V] underhand"
	+ "   [Right click] block   [F] kick"
	+ "\n[Space] jump   [Q] roll   [Ctrl] or [C] crouch   [G] throw   [X] lock on or let go   [Esc] pause"
)

const TOUCH_HELP: String = (
	"Push the stick past its ring to run, up to climb, down to crouch"
	+ "\nTouch the sword high or low to aim there, and slide on the shield"
)


## Adds every action that the Input Map does not have yet.
static func add_to_input_map() -> void:
	_add(
		MOVE_LEFT,
		[
			InputDefaults.key(KEY_A),
			InputDefaults.key(KEY_LEFT),
			InputDefaults.pad(JOY_BUTTON_DPAD_LEFT),
			InputDefaults.stick(JOY_AXIS_LEFT_X, -1.0),
		]
	)
	_add(
		MOVE_RIGHT,
		[
			InputDefaults.key(KEY_D),
			InputDefaults.key(KEY_RIGHT),
			InputDefaults.pad(JOY_BUTTON_DPAD_RIGHT),
			InputDefaults.stick(JOY_AXIS_LEFT_X, 1.0),
		]
	)
	_add(
		MOVE_DOWN,
		[
			InputDefaults.key(KEY_S),
			InputDefaults.key(KEY_DOWN),
			InputDefaults.pad(JOY_BUTTON_DPAD_DOWN),
			InputDefaults.stick(JOY_AXIS_LEFT_Y, 1.0),
		],
		0.5
	)
	_add(
		CLIMB_UP,
		[
			InputDefaults.key(KEY_W),
			InputDefaults.key(KEY_UP),
			InputDefaults.stick(JOY_AXIS_LEFT_Y, -1.0),
		],
		0.5
	)
	_add(CLIMB_LEAVE, [InputDefaults.key(KEY_SPACE), InputDefaults.pad(JOY_BUTTON_A)])
	_add(JUMP, [InputDefaults.key(KEY_SPACE), InputDefaults.pad(JOY_BUTTON_A)])
	_add(RUN, [InputDefaults.key(KEY_SHIFT), InputDefaults.pad(JOY_BUTTON_LEFT_STICK)])
	_add(
		CROUCH,
		[
			InputDefaults.key(KEY_CTRL),
			InputDefaults.key(KEY_C),
			InputDefaults.pad(JOY_BUTTON_RIGHT_STICK),
		]
	)
	_add(ROLL, [InputDefaults.key(KEY_Q), InputDefaults.pad(JOY_BUTTON_B)])
	# On the keyboard it is a tap of the run key, see [PlayerDevice].
	_add(DASH, [InputDefaults.pad(JOY_BUTTON_Y)])
	_add(
		THRUST,
		[
			InputDefaults.mouse(MOUSE_BUTTON_LEFT),
			InputDefaults.stick(JOY_AXIS_TRIGGER_RIGHT, 1.0),
		],
		0.4
	)
	_add(
		OVERHEAD,
		[
			InputDefaults.mouse(MOUSE_BUTTON_WHEEL_UP),
			InputDefaults.mouse(MOUSE_BUTTON_MIDDLE),
			InputDefaults.key(KEY_R),
			InputDefaults.pad(JOY_BUTTON_RIGHT_SHOULDER),
		]
	)
	_add(
		UNDERHAND,
		[
			InputDefaults.mouse(MOUSE_BUTTON_WHEEL_DOWN),
			InputDefaults.key(KEY_V),
			InputDefaults.pad(JOY_BUTTON_LEFT_SHOULDER),
		]
	)
	_add(
		GUARD,
		[
			InputDefaults.mouse(MOUSE_BUTTON_RIGHT),
			InputDefaults.stick(JOY_AXIS_TRIGGER_LEFT, 1.0),
		],
		0.4
	)
	_add(KICK, [InputDefaults.key(KEY_F), InputDefaults.pad(JOY_BUTTON_X)])
	_add(THROW, [InputDefaults.key(KEY_G), InputDefaults.pad(JOY_BUTTON_DPAD_UP)])
	_add(LOCK, [InputDefaults.key(KEY_X), InputDefaults.pad(JOY_BUTTON_BACK)])
	_add(PAUSE, [InputDefaults.key(KEY_ESCAPE), InputDefaults.pad(JOY_BUTTON_START)])


static func _add(action: StringName, events: Array[InputEvent], deadzone: float = 0.2) -> void:
	for event: InputEvent in events:
		if event is InputEventJoypadButton or event is InputEventJoypadMotion:
			# Any gamepad. Otherwise only the first one would count.
			event.device = ANY_GAMEPAD
	InputDefaults.add(action, events, deadzone)
