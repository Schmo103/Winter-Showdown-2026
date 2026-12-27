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
## No blow of a combo takes longer than this until the next one follows.
const LINK_MEMORY: float = 3.0

@export var body: FighterBody
@export var underhand_action: StringName = &"underhand"

## A button that was pressed while the next blow of a combo still waited for its moment.
var _after_next: StringName = &""

@onready var _fighter: FighterController = get_parent() as FighterController


func get_actions() -> Array[StringName]:
	var actions: Array[StringName] = super()
	actions.append(underhand_action)
	return actions


func _physics_process(delta: float) -> void:
	if input_enabled and character != null and character.definition != null:
		_read_buttons()
		_go_on_with_combo()
	super(delta)
	if input_enabled and character != null and character.definition != null:
		_raise_guard()


# The pad has the buttons.
func _unhandled_input(_event: InputEvent) -> void:
	pass


func _read_buttons() -> void:
	for action: StringName in get_actions():
		if not _fighter.pad.is_just_pressed(action):
			continue
		if action == guard_action:
			body.parry.press(body.rules)
		if action == ControlLayout.KICK and body.kick_back():
			_waiting = null
			continue
		_press(action)


## A block does not wait until the fighter could strike again.
func _raise_guard() -> void:
	var is_guard: bool = _waiting != null and _waiting == _held_clip and _held_action == guard_action
	if is_guard and character.can_guard() and _has_footing(_waiting):
		play(_waiting)


## If the button is still held, the block comes back up at the end of a blow or a stagger, not only once that has
## played out. The next blow of a combo goes first.
func _hold_again() -> void:
	super()
	if _waiting == null and _is_held(guard_action) and character.can_guard() and not body.combo.is_waiting():
		_press(guard_action)


## The next blow of a combo does not wait until the fighter could do something else. If the combo has ended,
## it never comes.
func _go_on_with_combo() -> void:
	if not _goes_on():
		return
	if body.combo.is_ready():
		if _has_footing(_waiting):
			play(body.combo.settle())
			var action: StringName = _after_next
			if not action.is_empty():
				_after_next = &""
				_press(action)
	elif body.combo.get_next() < 0:
		_waiting = null


## Returns whether the next blow of a combo waits for its moment.
func _goes_on() -> bool:
	return _waiting != null and body.rules.attacks.follows(_waiting)


func _is_held(action: StringName) -> bool:
	return input_enabled and _fighter.pad.is_pressed(action)


## A button pressed during a blow counts as soon as that is over, however early it came.
func _press(action: StringName) -> void:
	if _goes_on() and action in [attack_action, heavy_attack_action, underhand_action, ControlLayout.KICK]:
		# The next blow of the combo waits already, so this is for the one after it.
		if _after_next.is_empty():
			_after_next = action
		return
	_after_next = &""
	super(action)
	if _goes_on():
		# However early it came, it waits until it can follow.
		_waiting_time = LINK_MEMORY
		return
	var playing: ActionClip = character.get_action()
	if _waiting == null or playing == null or not (playing.strikes() or character.open_for > 0.0):
		return
	var left: float = maxf(playing.next_from - character.get_action_time(), 0.0) / playing.speed
	left = maxf(left, character.open_for)
	left += character.recoil.out_of_control + body.rules.hit_pause + SPARE_TIME
	_waiting_time = clampf(left, remember_time, LONGEST_MEMORY)


func _clip_for(action: StringName) -> ActionClip:
	var book: AttackBook = body.rules.attacks
	match action:
		attack_action:
			return body.pick_blow(AttackBook.Kind.THRUST)
		heavy_attack_action:
			return body.pick_blow(AttackBook.Kind.OVERHEAD)
		underhand_action:
			return body.pick_blow(AttackBook.Kind.UNDERHAND)
		guard_action:
			return book.find_guard(character.definition)
		ControlLayout.KICK:
			var next: ActionClip = body.combo.press(AttackBook.Kind.KICK)
			if next != null:
				return next
	var clip: ActionClip = super(action)
	var is_blow: bool = clip != null and clip.kind == ActionClip.Kind.ATTACK
	return book.prepare(clip) if is_blow else clip



func _add_default_bindings() -> void:
	ControlLayout.add_to_input_map()
