class_name AttackControls
extends CombatControls
## The addon's controls with a button for each way to strike: a thrust, an overhead that comes
## down and an underhand that comes up. The mouse decides where it lands. The guard button blocks
## high, in the middle or low, whichever the mouse is nearest to.

## Turning the wheel counts once. It counts again after it was still for this long, in seconds.
const WHEEL_REST: float = 0.12
## Added to the time that a pressed button is remembered for, and the longest that can be.
const SPARE_TIME: float = 0.2
const LONGEST_MEMORY: float = 0.8

@export var body: FighterBody
@export var underhand_action: StringName = &"underhand"

var _wheel_button: MouseButton = MOUSE_BUTTON_NONE
var _wheel_time: float = -WHEEL_REST


func get_actions() -> Array[StringName]:
	var actions: Array[StringName] = super()
	actions.append(underhand_action)
	return actions


func _unhandled_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if not button.pressed or not _starts_turning(button.button_index):
			return
	if input_enabled and event.is_action_pressed(guard_action):
		body.parry.press(body.rules)
	super(event)


## A flick of the wheel, and even more of two fingers on a trackpad, comes as many small steps.
func _starts_turning(button: MouseButton) -> bool:
	var now: float = float(Engine.get_physics_frames()) / Engine.physics_ticks_per_second
	var is_new: bool = button != _wheel_button or now - _wheel_time > WHEEL_REST
	_wheel_button = button
	_wheel_time = now
	return is_new


## A button pressed during a blow counts as soon as that is over, however early it came.
func _press(action: StringName) -> void:
	super(action)
	var playing: ActionClip = character.get_action()
	if _waiting == null or playing == null or not playing.strikes():
		return
	var left: float = maxf(playing.next_from - character.get_action_time(), 0.0) / playing.speed
	left += character.recoil.out_of_control + body.rules.hit_pause + SPARE_TIME
	_waiting_time = clampf(left, remember_time, LONGEST_MEMORY)


func _clip_for(action: StringName) -> ActionClip:
	var book: AttackBook = body.rules.attacks
	match action:
		attack_action:
			return book.find_attack(character.definition, AttackBook.Kind.THRUST)
		heavy_attack_action:
			return book.find_attack(character.definition, AttackBook.Kind.OVERHEAD)
		underhand_action:
			return book.find_attack(character.definition, AttackBook.Kind.UNDERHAND)
		guard_action:
			return book.find_guard(character.definition)
	var clip: ActionClip = super(action)
	var is_blow: bool = clip != null and clip.kind == ActionClip.Kind.ATTACK
	return book.prepare(clip) if is_blow else clip


func _add_default_bindings() -> void:
	InputDefaults.add(
		heavy_attack_action,
		[
			InputDefaults.mouse(MOUSE_BUTTON_WHEEL_UP),
			InputDefaults.mouse(MOUSE_BUTTON_MIDDLE),
			InputDefaults.key(KEY_R),
			InputDefaults.pad(JOY_BUTTON_Y),
		]
	)
	InputDefaults.add(
		underhand_action,
		[
			InputDefaults.mouse(MOUSE_BUTTON_WHEEL_DOWN),
			InputDefaults.key(KEY_V),
			InputDefaults.stick(JOY_AXIS_TRIGGER_LEFT, 1.0),
		]
	)
	super()
