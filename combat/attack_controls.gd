class_name AttackControls
extends CombatControls
## The addon's controls with a button for each of three attacks: a slash, an overhead and a
## thrust. All of them go toward the mouse.
##
## The attack button slashes and the heavy attack button strikes overhead. Behind a raised
## shield, all three strike with the shield.

## Turning the wheel counts once. It counts again after it was still for this long.
const WHEEL_REST_MSEC: int = 160

@export var rules: CombatRules
@export var thrust_action: StringName = &"thrust"

var _combo_kind: AttackBook.Kind = AttackBook.Kind.SLASH
var _combo: int = 0
var _wheel_button: MouseButton = MOUSE_BUTTON_NONE
var _wheel_time: int = -WHEEL_REST_MSEC


func get_actions() -> Array[StringName]:
	var actions: Array[StringName] = super()
	actions.append(thrust_action)
	return actions


func _unhandled_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if not button.pressed or not _starts_turning(button.button_index):
			return
	super(event)


## A flick of the wheel, and even more of two fingers on a trackpad, comes as many small steps.
func _starts_turning(button: MouseButton) -> bool:
	var now: int = Time.get_ticks_msec()
	var is_new: bool = button != _wheel_button or now - _wheel_time > WHEEL_REST_MSEC
	_wheel_button = button
	_wheel_time = now
	return is_new


func _clip_for(action: StringName) -> ActionClip:
	var kind: AttackBook.Kind = AttackBook.Kind.SLASH
	match action:
		attack_action:
			pass
		heavy_attack_action:
			kind = AttackBook.Kind.OVERHEAD
		thrust_action:
			kind = AttackBook.Kind.THRUST
		_:
			return super(action)
	if _is_held(guard_action) and not character.definition.get_shield_actions().is_empty():
		return super(heavy_attack_action if action == heavy_attack_action else attack_action)
	var clips: Array[ActionClip] = rules.attacks.find_clips(character.definition, kind)
	if clips.is_empty():
		return super(action) if action != thrust_action else null
	var goes_on: bool = character.get_action() != null and kind == _combo_kind
	_combo = _combo + 1 if goes_on else 0
	_combo_kind = kind
	return clips[_combo % clips.size()]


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
		thrust_action,
		[
			InputDefaults.mouse(MOUSE_BUTTON_WHEEL_DOWN),
			InputDefaults.key(KEY_V),
			InputDefaults.stick(JOY_AXIS_TRIGGER_LEFT, 1.0),
		]
	)
	super()
