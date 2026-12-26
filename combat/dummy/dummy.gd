class_name Dummy
extends FighterController
## Someone to fight. It turns to its opponent and stands there, attacks, or defends itself, and
## gets up again after it was killed.
##
## [FighterBrain] decides what it does, and this presses the buttons: it has the same blows,
## blocks, parries, steps and stamina as the player, and moves, jumps, rolls and climbs like them.

enum Mode { STAND, ATTACK, DEFEND }

const MODE_NAMES: Dictionary[Mode, String] = {
	Mode.STAND: "stands still", Mode.ATTACK: "attacks", Mode.DEFEND: "defends itself"
}
const BACKSTEP: StringName = &"backstep"
const DASH: StringName = &"dash"
## Someone else has to be nearer than this share of the way to its opponent to be worth turning to.
const STAYS_WITH: float = 0.6
## How far a blow can carry it, in pixels.
const LONGEST_LUNGE: float = 90.0
## How much the ground can rise over a step for it to walk on, in pixels.
const SLOPE_ROOM: float = 14.0
## It keeps facing the way it turned to for this many ticks.
const TURNS_BACK_AFTER: int = 12

@export var mode: Mode = Mode.STAND:
	set(value):
		mode = value
		if is_node_ready():
			brain.is_attacker = mode == Mode.ATTACK
			brain.reset()
			_lower_guard()
## Who it turns to.
@export var opponent: Node2D
## Time until it gets up again. 0 leaves it lying.
@export_range(0.0, 60.0, 0.5, "suffix:s") var get_up_time: float = 5.0
## How fast it walks while it blocks.
@export_range(0.0, 1000.0, 5.0, "suffix:px/s") var guarded_speed: float = 75.0
## Falling below this height puts it back at the start.
@export var fall_limit: float = 500.0

var footwork: FighterFootwork

var _down_time: float = 0.0
## The tick in which it last turned around.
var _turned_at: int = 0
## True while the blow that is playing was not held back yet.
var _is_telling: bool = false
## The blow that goes on with the combo, until it can start.
var _follow_up: ActionClip
## Whether it held the block button a tick ago. Only pressing it again can parry.
var _was_blocking: bool = false
## Whoever hit it since it last chose an opponent.
var _struck_by: FighterBody

@onready var brain: FighterBrain = $Brain
@onready var body: FighterBody = $Body
@onready var _start: Vector2 = position
@onready var _book: AttackBook = body.rules.attacks


func _ready() -> void:
	super()
	footwork = FighterFootwork.new(self, pad)
	brain.footwork = footwork
	body.died.connect(_on_died)
	body.was_hit.connect(_on_was_hit)
	var other: FighterBody = null
	if opponent != null:
		other = opponent.get_node_or_null(^"Body") as FighterBody
	brain.meet(body, other)
	brain.is_attacker = mode == Mode.ATTACK


func _physics_process(delta: float) -> void:
	if body.is_dead():
		velocity = Vector2.ZERO
		_down_time += delta
		if get_up_time > 0.0 and _down_time >= get_up_time:
			get_up()
		return
	if position.y > fall_limit:
		get_up()
	pad.next()
	if is_led:
		return
	if opponent != null:
		if mode != Mode.STAND:
			footwork.step(delta)
			brain.think(delta, _energy())
			_press_buttons()
		_face()
	(climbing as PadClimbControls).step(delta)
	super(delta)


## Returns whether the player it fights sees where it aims.
func shows_aim() -> bool:
	return mode != Mode.STAND and is_instance_valid(opponent) and not opponent is Dummy


## Puts it back where it started, whole.
func get_up() -> void:
	_down_time = 0.0
	position = _start
	velocity = Vector2.ZERO
	brain.reset()
	if stamina != null:
		stamina.fill(stamina_rules)
	reset_physics_interpolation()
	body.restore()


## Goes for whoever hit it, or else for the nearest of [param bodies] who is alive. It stays with one
## for a while, and finishes what it is doing first.
func choose_opponent(bodies: Array[FighterBody]) -> void:
	var current: FighterBody = brain.other
	var has_someone: bool = current in bodies and not current.is_dead()
	if has_someone and (footwork.is_busy() or not character.can_act()):
		return
	var best: FighterBody = null
	var nearest: float = INF
	for other: FighterBody in bodies:
		if not body.is_against(other) or other.is_dead():
			continue
		var gap: float = other.character.global_position.distance_to(global_position)
		if other == current:
			gap *= STAYS_WITH
		if other == _struck_by:
			gap = 0.0
		if gap < nearest:
			nearest = gap
			best = other
	_struck_by = null
	if best != null and best != current:
		face_off(best)


## Fights [param other] from now on.
func face_off(other: FighterBody) -> void:
	opponent = other.get_parent() as Node2D
	brain.meet(body, other)
	brain.reset()


## Turns to the opponent, or to where it goes while it is on its way to them.
func _face() -> void:
	var gap: float = opponent.global_position.x - global_position.x
	var is_on_its_way: bool = footwork.move == FighterFootwork.Move.TRAVEL and footwork.side != 0.0
	character.motion.has_look_target = true
	if is_on_its_way:
		_turn_to(footwork.side)
		character.motion.look_target = global_position + Vector2(footwork.side * 80.0, -70.0)
		return
	if absf(gap) > 8.0 and character.can_act():
		_turn_to(gap)
	character.motion.look_target = opponent.global_position - Vector2(0.0, 60.0)
	if mode != Mode.STAND and brain.mouse != Vector2.ZERO:
		character.motion.look_target = brain.mouse


## Turns to [param side], but not back and forth, as where the ground ends.
func _turn_to(side: float) -> void:
	if side * character.aim < 0.0:
		var now: int = Engine.get_physics_frames()
		if now - _turned_at < TURNS_BACK_AFTER:
			return
		_turned_at = now
	character.aim = side


## Does what the brain wants, as far as it can.
func _press_buttons() -> void:
	_hold_back()
	if brain.kicks_back:
		body.kick_back()
	_go_on_with_combo()
	if footwork.is_busy() or footwork.move == FighterFootwork.Move.TRAVEL:
		_lower_guard()
		_was_blocking = false
		return
	if brain.blocks:
		_raise_guard()
	else:
		_lower_guard()
	_was_blocking = brain.blocks
	if character.can_act() and not body.is_staggered() and _has_breath() and is_on_floor():
		if brain.blow != FighterBrain.NO_BLOW:
			if _can_lunge():
				_strike(brain.blow)
		elif brain.steps_back and _has_floor_behind():
			character.play_action(character.definition.find_action(BACKSTEP))
		elif brain.dash != 0.0:
			_dash(brain.dash)
	var side: float = signf(opponent.global_position.x - global_position.x) * brain.walk
	if side == 0.0 or not character.can_act() and not body.is_guarding():
		return
	if not _has_floor_at(side):
		return
	var share: float = absf(side)
	if body.is_guarding():
		share *= guarded_speed / movement.walk_speed
	pad.press(move_right_action if side > 0.0 else move_left_action, share)
	if brain.runs and not body.is_guarding():
		pad.press(run_action)


## Returns whether a blow that steps in would not take it over the end of the level.
func _can_lunge() -> bool:
	var gap: float = opponent.global_position.x - global_position.x
	var step: Vector2 = Vector2(clampf(gap, -LONGEST_LUNGE, LONGEST_LUNGE), 0.0)
	return footwork.find_floor(global_position + step) != null


func _strike(kind: AttackBook.Kind) -> void:
	var clip: ActionClip = body.pick_blow(kind)
	if clip != null:
		character.play_action(clip)


## Strikes the next blow of a combo as soon as the one before lets it, as the player does with
## [AttackControls].
func _go_on_with_combo() -> void:
	if brain.next_in_combo == FighterBrain.NO_BLOW or body.combo.get_next() < 0:
		_follow_up = null
		return
	# After a block nothing plays that it would have to wait for.
	var is_due: bool = body.combo.is_after_block()
	if not is_due:
		is_due = character.get_action_time() >= character.get_action().strike_from
	if _follow_up == null and is_due:
		var clip: ActionClip = body.pick_blow(brain.next_in_combo)
		if _book.follows(clip):
			_follow_up = clip
	if _follow_up != null and body.combo.is_ready() and _has_breath() and is_on_floor():
		var next: ActionClip = body.combo.settle(_follow_up)
		_follow_up = null
		character.play_action(next)


## Dashes toward the opponent, or away from them if [param way] is below 0.
func _dash(way: float) -> void:
	var clip: ActionClip = character.definition.find_action(DASH)
	var side: float = signf(opponent.global_position.x - global_position.x) * way
	if clip != null and can_start(clip) and _has_floor_at(side):
		character.play_action(clip, side)


## Stops at the top of a blow for a moment.
func _hold_back() -> void:
	var clip: ActionClip = character.get_action()
	if not _is_telling or clip == null or not clip.strikes():
		return
	if character.get_action_time() >= clip.strike_from * 0.85:
		_is_telling = false
		character.pause_action(brain.tell)


func _raise_guard() -> void:
	var wanted: ActionClip = _book.find_guard(character.definition)
	var clip: ActionClip = character.get_action()
	if wanted == null or clip == wanted or not character.can_act():
		return
	if not _was_blocking:
		body.parry.press(body.rules)
	character.play_action(wanted)


func _lower_guard() -> void:
	if body.is_guarding():
		character.stop_action()


func _on_action_started(clip: ActionClip) -> void:
	super(clip)
	_is_telling = clip.strikes() and brain.wants_tell()


func _on_was_hit(blow: Blow, _outcome: Vitals.Outcome, _was_blocked: bool) -> void:
	_struck_by = blow.attacker


func _on_died() -> void:
	footwork.stop()
	climbing.let_go()


func _has_breath() -> bool:
	return stamina == null or not stamina.is_out_of_breath


## Returns the share of its stamina that is left.
func _energy() -> float:
	if stamina == null:
		return 1.0
	return 0.0 if stamina.is_out_of_breath else stamina.amount / stamina_rules.most


func _has_floor_behind() -> bool:
	return _has_floor_at(-signf(opponent.global_position.x - global_position.x) * 3.0)


## Returns whether it can go [param side] without walking off or into something.
func _has_floor_at(side: float) -> bool:
	# Looked at from a little higher, because a slope is no wall.
	var from: Transform2D = global_transform.translated(Vector2(0.0, -SLOPE_ROOM))
	var way: Vector2 = Vector2(side * 18.0, 0.0)
	if test_move(from, way):
		return false
	return test_move(from.translated(way), Vector2(0.0, SLOPE_ROOM + 24.0))
