class_name AttackControls
extends CombatControls
## The addon's controls with a button for each way to strike: a thrust, an overhead that comes
## down and an underhand that comes up. The mouse decides where it lands. The guard button blocks
## high, in the middle or low, whichever the mouse is nearest to.
##
## The buttons come from the [VirtualPad] of the fighter.

## Added to the time that a pressed button is remembered for, and the longest that can be.
const SPARE_TIME: float = 0.2
const LONGEST_MEMORY: float = 0.8

@export var body: FighterBody
@export var underhand_action: StringName = &"underhand"

@onready var _fighter: FighterController = get_parent() as FighterController


func get_actions() -> Array[StringName]:
	var actions: Array[StringName] = super()
	actions.append(underhand_action)
	return actions


func _physics_process(delta: float) -> void:
	if input_enabled and character != null and character.definition != null:
		_read_buttons()
	super(delta)


# The pad has the buttons.
func _unhandled_input(_event: InputEvent) -> void:
	pass


func _read_buttons() -> void:
	for action: StringName in get_actions():
		if not _fighter.pad.is_just_pressed(action):
			continue
		if action == guard_action:
			body.parry.press(body.rules)
		_press(action)


func _is_held(action: StringName) -> bool:
	return input_enabled and _fighter.pad.is_pressed(action)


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
	ControlLayout.add_to_input_map()
