class_name FighterBrain
extends Node
## Decides what a fighter that nobody plays does. It only says what a player could: which way
## to walk, where the mouse is, whether to hold the block, and which button to press.
##
## It sees its opponent a moment late, as people do, and aims by moving its mouse at a limited
## speed and a little off. It looks for parts of the body that the opponent's block leaves
## open, remembers how high they usually block and strike, punishes blows that missed or were
## parried, and answers blows with a block, a parry, a step back, a roll or a jump over them. It goes on
## with the combos of its weapon, kicks a guard open and kicks back.
##
## It is no wall: its guard is up only now and then, it can read a blow wrong, and it gets sloppier the more
## it had to block. [Difficulty] says how much of all that.
##
## [FighterFootwork] gets it to where the opponent is, also onto other platforms, and past them.

## What it does about a blow that it sees coming.
enum Answer { NONE, BLOCK, PARRY, STEP_BACK, ROLL, LEAP }
## What it is up to when nothing is coming.
enum Plan { WATCH, GO_IN, BACK_OFF }

const NO_BLOW: int = -1
## Nearer than this it makes room before it strikes, in character pixels.
const CLOSEST: float = 30.0
## How near it gets for a kick, with the step that a kick takes, in character pixels.
const KICKS_FROM: float = 98.0
## How near to its goal the mouse has to be before it strikes, in pixels.
const ON_TARGET: float = 6.0
## Someone this much higher or lower is out of reach, in pixels.
const LEVEL_WITH: float = 70.0
## It can dash in if it has this much further to go than its blow reaches, in pixels.
const DASH_FROM: Vector2 = Vector2(45.0, 120.0)
## The least and the most time that it holds its guard up or down before it thinks again.
const GUARD_MOOD: Vector2 = Vector2(0.45, 1.2)
## How high it holds its mouse for a low, a middle and a high guard, in pixels above the feet.
const GUARD_HEIGHTS: Vector3 = Vector3(22.0, 60.0, 88.0)
## What each block in a row leaves of the chance for the next one, and how long without one it takes to be
## fresh again.
const BLOCKS_TIRE: float = 0.72
const FRESH_AFTER: float = 2.5
## The least and the most time that it takes to go on with a combo after a block.
const COUNTERS_IN: Vector2 = Vector2(0.12, 0.35)
## How much further than usual it does that from, in pixels, as whoever was blocked can't get away.
const LUNGES: float = 25.0
## How much more it likes a blow that begins a combo.
const LIKES_COMBOS: float = 1.35
## Distances from which it jumps over the opponent, in pixels.
const LEAP_FROM: Vector2 = Vector2(78.0, 125.0)
## How often it gets behind them with a jump rather than a roll, where there is room for both.
const JUMPS: float = 0.75
## Ground it wants to have behind it, in pixels.
const ROOM_BEHIND: float = 55.0
## It strikes from this share of how far a blow reaches at the most, since they may step back.
const SURE_REACH: float = 0.8
## It runs if it has this much further to go than its weapon reaches, in pixels.
const RUN_FROM: float = 55.0
## Parts it aims at: the head, the chest, the thigh and the shin that is in front.
const TARGETS: Array[int] = [
	BodyZone.Id.HEAD, BodyZone.Id.TORSO, BodyZone.Id.NEAR_THIGH, BodyZone.Id.NEAR_SHIN
]
const BLOWS: Array[AttackBook.Kind] = [
	AttackBook.Kind.THRUST, AttackBook.Kind.OVERHEAD, AttackBook.Kind.UNDERHAND
]


## What it saw of the opponent at one moment.
class Sight:
	extends RefCounted
	var place: Vector2
	var look: Vector2
	var clip: ActionClip
	var clip_time: float
	var is_guarding: bool
	var stance: GuardStance.Id
	## Can do nothing: parried, kicked open, or lying down.
	var is_helpless: bool
	## Whether they missed or were blocked and can't do anything yet.
	var is_open: bool
	var is_untouchable: bool
	var is_grounded: bool


## How well it picks its blows, times its parries and sees through a block. 0 is a beginner.
@export_range(0.0, 1.0, 0.01) var skill: float = 0.6
## How long it takes to see what the opponent does.
@export_range(0.0, 1.0, 0.01, "suffix:s") var reaction_time: float = 0.22
## How far off its mouse is on average, and how fast it moves it.
@export_range(0.0, 100.0, 0.5, "suffix:px") var aim_error: float = 4.0
@export_range(50.0, 5000.0, 10.0, "suffix:px/s") var hand_speed: float = 650.0
@export_group("Attacking")
## The least and the most time between two attacks.
@export var attack_pause: Vector2 = Vector2(0.4, 1.1)
## How long it holds a blow back, ready to strike. It does not when it punishes a mistake.
@export_range(0.0, 1.0, 0.01, "suffix:s") var tell: float = 0.16
## How often it goes on with another blow after one that hit, and how many in a row at most.
@export_range(0.0, 1.0, 0.01) var follow_up_share: float = 0.6
@export var longest_series: int = 3
## How often it goes on with a combo after each hit of it.
@export_range(0.0, 1.0, 0.01) var combo_share: float = 0.5
## How often it answers a block with the combo of its weapon that begins with one. Whoever was blocked can do
## nothing about it.
@export_range(0.0, 1.0, 0.01) var counter_share: float = 0.35
## How often it kicks someone who holds their guard up.
@export_range(0.0, 1.0, 0.01) var kick_share: float = 0.5
@export_group("Defending")
## How often it blocks, parries and steps back from a blow, when it attacks and when it
## defends itself. What is missing to 1 is how often it does nothing.
@export var attacker_answers: Vector3 = Vector3(0.36, 0.06, 0.12)
@export var defender_answers: Vector3 = Vector3(0.5, 0.12, 0.08)
## How far its mouse is off, up or down, on average, while it blocks. Near a border that is the wrong
## stance.
@export_range(0.0, 100.0, 0.5, "suffix:px") var block_error: float = 8.0
## How often it holds its guard up near the opponent while no blow is coming, when it attacks and when it
## defends itself.
@export var guard_shares: Vector2 = Vector2(0.3, 0.65)
## How often it blocks a blow the wrong way.
@export_range(0.0, 1.0, 0.01) var misread_share: float = 0.25
## How often it tries to get out of a combo, for each blow after the first one that hit it.
@export_range(0.0, 1.0, 0.01) var escape_share: float = 0.22
## How often it steps back from a kick that it sees, and kicks back after one that hit it.
@export_range(0.0, 1.0, 0.01) var dodge_kick_share: float = 0.35
@export_range(0.0, 1.0, 0.01) var kick_back_share: float = 0.25
## How often it strikes back after a block. After a parry it always does.
@export_range(0.0, 1.0, 0.01) var riposte_share: float = 0.55
## How often it gets out of the way or behind the opponent with a roll or a jump, where it could
## also step back or stay. 0 only walks and runs.
@export_range(0.0, 1.0, 0.01) var mobility: float = 0.45
## The least and the most time between two thoughts of getting behind the opponent.
@export var move_pause: Vector2 = Vector2(0.7, 1.7)
## Shares of its stamina at which it backs off to rest, and comes back.
@export var rest_shares: Vector2 = Vector2(0.25, 0.65)

## What it wants now. [Dummy] reads these every tick.
var walk: float = 0.0
var runs: bool = false
var mouse: Vector2 = Vector2.ZERO
var blocks: bool = false
var steps_back: bool = false
## An [enum AttackBook.Kind], or [constant NO_BLOW].
var blow: int = NO_BLOW
## The blow that goes on with the combo that is playing, or [constant NO_BLOW].
var next_in_combo: int = NO_BLOW
## The way it dashes, or 0.
var dash: float = 0.0
## True in the tick in which it kicks back.
var kicks_back: bool = false

var body: FighterBody
var other: FighterBody
## Its legs. [Dummy] fills it in.
var footwork: FighterFootwork
## True to go for the opponent, false to only defend itself and strike back.
var is_attacker: bool = false

var _seen: Array[Sight] = []
var _plan: Plan = Plan.WATCH
var _wait: float = 0.6
## The next blow: which one, at which part, and how high that is now.
var _next_blow: int = NO_BLOW
var _target: int = BodyZone.Id.TORSO
var _error: float = 0.0
var _last_blow: int = NO_BLOW
var _in_a_row: int = 0
## The blow of the opponent that it answers.
var _watched: ActionClip
var _watched_time: float = 0.0
var _answer: Answer = Answer.NONE
var _punishes: bool = false
var _is_resting: bool = false
var _energy: float = 1.0
var _move_wait: float = 1.0
## True while it rolls or jumps past the opponent, to strike from there.
var _gets_behind: bool = false
## True if it jumps back before anything else.
var _hops: bool = false
var _is_getting_up: bool = false
var _their_floor: LevelMap.Floor
## How often the opponent blocks, how often in each stance, and how high they usually strike.
var _their_blocking: float = 0.3
var _their_stances: PackedFloat32Array = [0.25, 0.5, 0.25]
var _their_aim: float = 62.0
## Whether it feels like holding its guard up, how high, and for how long.
var _has_guard_up: bool = false
var _guard_guess: float = GUARD_HEIGHTS.y
var _mood_left: float = 0.0
## Blocks in a row, and the time since the last one.
var _blocks_in_a_row: int = 0
var _since_block: float = 0.0
## Which stance it takes against the blow that it answers instead of the right one, or -1.
var _misread_as: int = -1
## Whether it goes on with its combo.
var _goes_on: bool = false
## Time until it goes on with a combo after a block, or below 0.
var _counter_in: float = -1.0
## Time until it kicks back, or below 0.
var _kick_back_in: float = -1.0
## True once it has thought again about the blow it chose, because of the guard in its way.
var _thought_again: bool = false
var _traits: Difficulty.Traits = Difficulty.get_traits()


## Forgets the fight, but not how the opponent fights.
func reset() -> void:
	_seen.clear()
	_plan = Plan.WATCH
	_wait = 0.6
	_next_blow = NO_BLOW
	_in_a_row = 0
	_watched = null
	_punishes = false
	_is_resting = false
	_gets_behind = false
	_hops = false
	_their_floor = null
	_has_guard_up = false
	_mood_left = 0.0
	_blocks_in_a_row = 0
	_goes_on = false
	_counter_in = -1.0
	_kick_back_in = -1.0
	if footwork != null:
		footwork.stop()
	_let_go()


## Listens to what happens to both fighters, and no more to who it fought before.
func meet(me: FighterBody, opponent: FighterBody) -> void:
	body = me
	if is_instance_valid(other) and other.was_hit.is_connected(_on_landed):
		other.was_hit.disconnect(_on_landed)
	other = opponent
	if not body.was_hit.is_connected(_on_struck):
		body.was_hit.connect(_on_struck)
	if other != null:
		other.was_hit.connect(_on_landed)


## Decides for this tick. [param energy] is its share of stamina left, or 0 out of breath.
func think(delta: float, energy: float) -> void:
	_let_go()
	_traits = Difficulty.get_traits()
	if other == null or other.is_dead() or other.vitals == null:
		_seen.clear()
		return
	var sight: Sight = _look(delta)
	_learn(sight, delta)
	_wait -= delta
	if energy <= rest_shares.x:
		_is_resting = true
	elif energy >= rest_shares.y:
		_is_resting = false
	_energy = energy
	_move_wait -= delta
	_step_guard_mood(delta)
	_step_kick_back(delta)
	var gap: float = absf(sight.place.x - _place().x)
	if footwork.is_busy():
		_move_mouse(sight.place - Vector2(0.0, _their_aim), delta)
		return
	if _gets_behind:
		_gets_behind = false
		_plan = Plan.GO_IN
		_next_blow = NO_BLOW
	if _is_striking():
		_go_on_with_combo(delta)
		return
	_goes_on = false
	if _counter(sight, gap, delta) or _roll_up(sight):
		return
	if _go_after(sight, gap, delta):
		return
	_notice_blow(sight)
	if _watched != null and gap < _reach_of(other) + 25.0 and _answer != Answer.NONE:
		_do_answer(sight, gap, delta)
		return
	if _can_punish(sight, gap):
		_go_for(sight, gap, delta)
		return
	_punishes = false
	if _get_behind(sight, gap):
		return
	if _is_resting:
		_keep_away(sight, gap, 50.0, delta)
	elif is_attacker or _plan == Plan.GO_IN:
		_attack(sight, gap, delta)
	else:
		_hold_ground(sight, gap, delta)


## Follows an opponent who is out of reach above or below, or on another platform. Returns false
## if they are on its level.
func _go_after(sight: Sight, gap: float, delta: float) -> bool:
	var mine: LevelMap.Floor = footwork.get_floor()
	if sight.is_grounded or _their_floor == null:
		_their_floor = footwork.find_floor(sight.place)
	var is_level: bool = absf(sight.place.y - _place().y) <= LEVEL_WITH
	var is_apart: bool = mine != null and _their_floor != null and mine != _their_floor
	if is_level and (not is_apart or gap < _reach_of(body)):
		if footwork.move == FighterFootwork.Move.TRAVEL:
			footwork.stop()
		return false
	_watched = null
	_move_mouse(sight.place - Vector2(0.0, 60.0), delta)
	if not is_attacker or not body.character.can_act():
		return true
	if is_apart and footwork.travel(_their_floor, sight.place.x, _can_run()):
		return true
	footwork.stop()
	# They are in the air or climb, so it waits below them.
	if gap > _reach_of(body) * 0.7:
		walk = 1.0
		runs = gap > _reach_of(body) + RUN_FROM and _can_run()
	return true


## Rolls out of the way while it gets up from the ground. Returns whether it does.
func _roll_up(sight: Sight) -> bool:
	var was_getting_up: bool = _is_getting_up
	_is_getting_up = body.is_down() and body.character.can_act()
	if not _is_getting_up or was_getting_up or randf() > mobility:
		return false
	return _roll(sight, randf() < 0.5)


## From time to time gets to the other side of the opponent, more often if they block a lot or if
## it has no ground left behind it. Returns whether it does.
func _get_behind(sight: Sight, gap: float) -> bool:
	if _move_wait > 0.0 or sight.is_untouchable or sight.is_helpless:
		return false
	if gap > LEAP_FROM.y or not body.character.can_act():
		return false
	_move_wait = randf_range(move_pause.x, move_pause.y)
	var way: float = signf(sight.place.x - _place().x)
	var is_cornered: bool = not footwork.is_safe(_place().x - way * ROOM_BEHIND)
	var wish: float = 0.5 * _their_blocking + (0.8 if is_cornered else 0.0)
	wish += 0.4 if is_attacker else 0.0
	if randf() > wish * mobility:
		return false
	return _pass(sight, gap, JUMPS)


## Gets past the opponent, by a jump rather than a roll as often as [param leap_share] says.
func _pass(sight: Sight, gap: float, leap_share: float) -> bool:
	var leaps: bool = gap >= LEAP_FROM.x and gap <= LEAP_FROM.y and randf() < leap_share
	if leaps:
		_gets_behind = footwork.leap_over(other.character.body, sight.place.x)
	if not _gets_behind and gap + 20.0 < footwork.get_roll_length():
		_gets_behind = _roll(sight, false)
	return _gets_behind


## Rolls past the opponent, or away from them. If there is no ground there, the other way.
func _roll(sight: Sight, away: bool) -> bool:
	if _energy <= rest_shares.x * 0.5:
		return false
	return footwork.roll(sight.place.x, away) or footwork.roll(sight.place.x, not away)


func _can_run() -> bool:
	return _energy > rest_shares.x + 0.1 and not _is_resting


## Returns whether it holds the blow that is playing back for a moment.
func wants_tell() -> bool:
	return not _punishes and _in_a_row == 0


## Goes on with a combo that has hit so far, now and then.
func _go_on_with_combo(delta: float) -> void:
	if not _goes_on:
		return
	next_in_combo = body.combo.get_next()
	_move_mouse(other.get_zone_place(_target) + Vector2(0.0, _error), delta)


## Goes on from a block with the combo that begins with one. Returns whether it is about to.
func _counter(sight: Sight, gap: float, delta: float) -> bool:
	if _counter_in < 0.0 or not body.combo.is_after_block() or gap > _reach_of(body) + LUNGES:
		_counter_in = -1.0
		return false
	_move_mouse(_target_place(sight), delta)
	_counter_in = maxf(_counter_in - delta, 0.0)
	# It keeps its guard up until then.
	blocks = true
	if _counter_in <= 0.0:
		next_in_combo = body.combo.get_next()
	return true


## Thinks from time to time about whether to hold the guard up, and guesses how high.
func _step_guard_mood(delta: float) -> void:
	_since_block += delta
	if _since_block > FRESH_AFTER:
		_blocks_in_a_row = 0
	_mood_left -= delta
	if _mood_left > 0.0:
		return
	_mood_left = randf_range(GUARD_MOOD.x, GUARD_MOOD.y)
	var share: float = guard_shares.x if is_attacker else guard_shares.y
	_has_guard_up = randf() < share * _traits.defense
	var usual: GuardStance.Id = _stance_at(_their_aim)
	_guard_guess = GUARD_HEIGHTS[usual if randf() < 0.5 else randi_range(0, 2)]


## Lets its guard down for [param seconds].
func _drop_guard(seconds: float) -> void:
	_has_guard_up = false
	_mood_left = seconds


func _step_kick_back(delta: float) -> void:
	if _kick_back_in < 0.0:
		return
	_kick_back_in -= delta
	kicks_back = _kick_back_in < 0.0


func _stance_at(height: float) -> GuardStance.Id:
	if height < (GUARD_HEIGHTS.x + GUARD_HEIGHTS.y) * 0.5:
		return GuardStance.Id.LOW
	if height > (GUARD_HEIGHTS.y + GUARD_HEIGHTS.z) * 0.5:
		return GuardStance.Id.HIGH
	return GuardStance.Id.MID


func _get_skill() -> float:
	return clampf(skill + _traits.skill, 0.0, 1.0)


func _get_reaction_time() -> float:
	return reaction_time * _traits.reaction


func _pick_pause() -> float:
	return randf_range(attack_pause.x, attack_pause.y) * _traits.pause


func _let_go() -> void:
	walk = 0.0
	runs = false
	blocks = false
	steps_back = false
	blow = NO_BLOW
	next_in_combo = NO_BLOW
	dash = 0.0
	kicks_back = false


## Remembers what the opponent does now and returns what they did a moment ago.
func _look(delta: float) -> Sight:
	var now: Sight = Sight.new()
	var character: DamageableCharacter = other.character
	now.place = character.global_position
	now.look = other.get_aim()
	if not character.motion.has_look_target:
		now.look = now.place - Vector2(0.0, _their_aim)
	now.clip = character.get_action()
	now.clip_time = character.get_action_time()
	now.is_guarding = other.is_guarding()
	now.stance = other.stance
	now.is_untouchable = other.is_rolling()
	now.is_grounded = _is_grounded(character.body)
	now.is_helpless = not now.is_untouchable and (other.is_staggered() or other.is_down())
	now.is_open = not now.is_untouchable and other.is_open()
	_seen.append(now)
	var late: int = roundi(_get_reaction_time() / delta)
	while _seen.size() > late + 1:
		_seen.remove_at(0)
	return _seen[0]


func _is_grounded(of: CharacterBody2D) -> bool:
	var fighter: FighterController = of as FighterController
	if fighter != null and fighter.climbing != null and fighter.climbing.is_climbing():
		return false
	return of.is_on_floor()


func _learn(sight: Sight, delta: float) -> void:
	if sight.clip == null and not sight.is_guarding:
		_their_blocking = lerpf(_their_blocking, 0.0, delta * 0.15)
	if sight.is_guarding:
		_their_blocking = lerpf(_their_blocking, 1.0, delta * 0.5)
		for stance: int in _their_stances.size():
			var now: float = 1.0 if stance == sight.stance else 0.0
			_their_stances[stance] = lerpf(_their_stances[stance], now, delta * 0.8)


## Sees a new blow coming and decides once what to do about it.
func _notice_blow(sight: Sight) -> void:
	var clip: ActionClip = sight.clip
	if clip == null or not clip.strikes() or sight.clip_time > clip.strike_to or sight.is_helpless:
		_watched = null
		return
	var is_same: bool = clip == _watched and sight.clip_time >= _watched_time
	_watched_time = sight.clip_time
	if is_same:
		return
	_watched = clip
	_error = randfn(0.0, block_error)
	_misread_as = -1
	var kind: AttackBook.Kind = body.rules.attacks.kind_of(clip)
	if kind == AttackBook.Kind.KICK:
		var dodges: bool = randf() < dodge_kick_share * _traits.defense
		_answer = _pick_dodge(kind) if dodges else Answer.NONE
		return
	_their_aim = lerpf(_their_aim, _height_of(_find_goal_of(sight)), 0.35)
	_answer = Answer.NONE
	if body.rules.attacks.follows(clip):
		# In the middle of a combo there is hardly time for more than a guard.
		if randf() < escape_share * _traits.defense:
			_answer = Answer.BLOCK
			_misread(sight)
		return
	var shares: Vector3 = attacker_answers if is_attacker else defender_answers
	shares *= _traits.defense * pow(BLOCKS_TIRE, _blocks_in_a_row)
	_misread(sight)
	var luck: float = randf()
	if luck < shares.x:
		_answer = Answer.BLOCK
	elif luck < shares.x + shares.y:
		_answer = Answer.PARRY
	elif luck < shares.x + shares.y + shares.z:
		_answer = _pick_dodge(kind)


## Now and then it takes the blow for another one.
func _misread(sight: Sight) -> void:
	if randf() < misread_share * _traits.misreads:
		var right: GuardStance.Id = _stance_at(_height_of(_find_goal_of(sight)))
		_misread_as = (right + randi_range(1, 2)) % 3


## Returns where the opponent strikes: where they look, or where their heavy attack always goes.
func _find_goal_of(sight: Sight) -> Vector2:
	if sight.clip == null:
		return sight.look
	if other.finisher != null:
		return Vector2(sight.look.x, _place().y - _guard_height(other.finisher.get_stance()))
	match body.rules.attacks.kind_of(sight.clip):
		AttackBook.Kind.OVERHEAD:
			return Vector2(sight.look.x, body.get_zone_place(BodyZone.Id.HEAD).y)
		AttackBook.Kind.UNDERHAND:
			return Vector2(sight.look.x, body.get_zone_place(BodyZone.Id.NEAR_SHIN).y)
	return sight.look


## Only a heavy attack takes long enough to jump over whoever strikes it.
func _pick_dodge(kind: AttackBook.Kind) -> Answer:
	if randf() > mobility:
		return Answer.STEP_BACK
	return Answer.LEAP if AttackBook.is_heavy(kind) and randf() < 0.4 else Answer.ROLL


func _do_answer(sight: Sight, gap: float, delta: float) -> void:
	# Blocks go where the opponent aims, on the part of the body that is nearest to it.
	var spot: float = body.nearest_to(_find_goal_of(sight)).y
	if _misread_as >= 0:
		spot = _place().y - _guard_height(_misread_as)
	_move_mouse(Vector2(_front(), spot + _error), delta, 1.6)
	match _answer:
		Answer.BLOCK:
			blocks = true
		Answer.PARRY:
			# It knows the blow, so it can tell when it will land.
			var lands_in: float = (_watched.strike_from - _watched_time) / _watched.speed
			blocks = lands_in - _get_reaction_time() < lerpf(-0.05, 0.03, _get_skill())
		Answer.STEP_BACK:
			steps_back = true
			walk = -1.0
		Answer.ROLL, Answer.LEAP:
			if not body.character.can_act():
				return
			var leap_share: float = 1.0 if _answer == Answer.LEAP else 0.0
			var passes: bool = randf() < 0.6 and _pass(sight, gap, leap_share)
			if not passes and not _roll(sight, true):
				_answer = Answer.STEP_BACK


## Keeps its block up near an opponent and lets them come.
func _hold_ground(sight: Sight, gap: float, delta: float) -> void:
	var reach: float = _reach_of(other)
	_move_mouse(Vector2(_front(), _place().y - _guard_guess * body.get_size()), delta)
	if sight.is_untouchable:
		walk = -1.0 if gap < reach else 0.0
		return
	blocks = _has_guard_up and gap < reach + 30.0
	if gap < (body.rules.fighting_gap + 6.0) * body.get_size():
		# Too near for a kick to be seen in time.
		walk = -1.0


## Stays [param room] away from where the opponent can reach.
func _keep_away(_sight: Sight, gap: float, room: float, delta: float) -> void:
	var reach: float = _reach_of(other)
	_move_mouse(Vector2(_front(), _place().y - _guard_guess * body.get_size()), delta)
	blocks = _has_guard_up and gap < reach + 5.0
	if gap < reach + room:
		walk = -1.0


func _guard_height(stance: int) -> float:
	return GUARD_HEIGHTS[stance] * body.get_size()


func _attack(sight: Sight, gap: float, delta: float) -> void:
	var near: float = _reach_of(other) + 16.0
	match _plan:
		Plan.BACK_OFF:
			if _hops and body.character.can_act():
				_hops = false
				if footwork.hop_back(sight.place.x):
					return
			_keep_away(sight, gap, 20.0, delta)
			if _wait <= 0.0 or gap >= near + 4.0:
				_plan = Plan.WATCH
		Plan.WATCH:
			_move_mouse(Vector2(_front(), _place().y - _guard_guess * body.get_size()), delta)
			blocks = _has_guard_up and gap < near and not sight.is_untouchable
			if gap > near + 10.0:
				walk = 1.0
				runs = gap > near + RUN_FROM and _can_run()
			elif gap < near - 14.0 or sight.is_untouchable:
				walk = -0.6
			if _wait <= 0.0 and not sight.is_untouchable:
				_plan = Plan.GO_IN
				_thought_again = false
				_choose(sight, gap)
		Plan.GO_IN:
			if sight.is_untouchable:
				_plan = Plan.WATCH
				return
			_go_for(sight, gap, delta)


## Walks up to the opponent and strikes the blow it has chosen as soon as that reaches.
func _go_for(sight: Sight, gap: float, delta: float) -> void:
	if _next_blow == NO_BLOW:
		_choose(sight, gap)
	_move_mouse(_target_place(sight), delta)
	var is_kick: bool = _next_blow == AttackBook.Kind.KICK
	var reach: float = _kick_reach() if is_kick else _reach_of(body) - 6.0
	if gap > reach:
		walk = 1.0
		runs = gap > reach + RUN_FROM and _can_run()
		_dash_in(sight, gap - reach, delta)
		return
	if gap < CLOSEST * body.get_size() and not _punishes:
		# Chest to chest there is no room to swing.
		walk = -1.0
		return
	if sight.is_guarding and not is_kick and not _punishes and not _thought_again:
		# They will block that. It looks for a way around or through the guard.
		_thought_again = true
		if randf() < _get_skill():
			_choose(sight, gap)
			return
	if mouse.distance_to(_target_place(sight)) > ON_TARGET:
		# The blow goes where the mouse is when it starts.
		return
	blow = _next_blow
	_last_blow = _next_blow
	_next_blow = NO_BLOW
	_plan = Plan.WATCH if is_attacker else Plan.BACK_OFF
	_wait = _pick_pause()


## Now and then covers the last bit of the way with a dash.
func _dash_in(sight: Sight, way: float, delta: float) -> void:
	if way < DASH_FROM.x or way > DASH_FROM.y or not sight.is_grounded or not _can_run():
		return
	# About twice a second at the most.
	if randf() < mobility * 2.0 * delta:
		dash = 1.0


## Returns whether the opponent is open and near enough to get there in time.
func _can_punish(sight: Sight, gap: float) -> bool:
	if sight.is_untouchable or _is_resting:
		return false
	var is_open: bool = sight.is_helpless or sight.is_open
	var clip: ActionClip = sight.clip
	if clip != null and clip.strikes() and sight.clip_time > clip.strike_to:
		# They missed, or were blocked.
		is_open = gap < _reach_of(body) + 18.0
	if not is_open:
		return false
	if not _punishes:
		_punishes = randf() < _notice_share()
		if _punishes:
			_choose(sight, gap)
	return _punishes and gap < _reach_of(body) + 90.0


## How likely it is each tick to notice an opening. The better it is, the sooner it does.
func _notice_share() -> float:
	return lerpf(0.02, 0.3, _get_skill())


## Weighs every blow at every part of the body and takes the one that promises the most.
func _choose(sight: Sight, gap: float) -> void:
	var rules: CombatRules = body.rules
	var best: float = -INF
	_error = randfn(0.0, aim_error)
	if _is_time_to_kick(sight):
		_next_blow = AttackBook.Kind.KICK
		_target = BodyZone.Id.TORSO
		return
	for kind: int in BLOWS:
		if rules.attacks.find_attack(body.character.definition, kind) == null:
			continue
		if _punishes and not sight.is_helpless and AttackBook.is_heavy(kind):
			# After a miss or a block there is only time for a quick blow.
			continue
		for zone: int in TARGETS:
			if not other.vitals.has(zone) or not _goes_for(kind, zone):
				continue
			var worth: float = rules.kind_damage[kind] * rules.health_shares[zone]
			if other.vitals.armor[zone] > 0.0:
				worth *= 1.0 - 0.6 * rules.kind_stopped[kind]
			worth *= 1.0 - 0.9 * _blocked_share(sight, zone, kind)
			worth *= _suits(kind, zone)
			if rules.attacks.find_combo(body.character.definition, kind) != null:
				worth *= LIKES_COMBOS
			if kind == AttackBook.Kind.OVERHEAD and _punishes:
				worth *= 1.15
			if kind == _last_blow:
				worth *= 0.7
			worth *= randf_range(_get_skill() * 0.6, 1.0)
			if worth > best:
				best = worth
				_next_blow = kind
				_target = zone
	if best == -INF and _can_kick():
		_next_blow = AttackBook.Kind.KICK
		_target = BodyZone.Id.TORSO


func _can_kick() -> bool:
	var kick: ActionClip = body.rules.attacks.find_attack(
		body.character.definition, AttackBook.Kind.KICK
	)
	return kick != null


## A kick opens a guard and stuns who has none. It is no use on someone who is open already, and not twice
## in a row.
func _is_time_to_kick(sight: Sight) -> bool:
	if _punishes or _last_blow == AttackBook.Kind.KICK or not _can_kick():
		return false
	return randf() < kick_share * (1.0 if sight.is_guarding else 0.2 + _their_blocking * 0.4)


## Returns how likely a block is in the way of a blow of [param kind] at [param zone].
func _blocked_share(sight: Sight, zone: int, kind: int) -> float:
	if sight.is_helpless:
		return 0.0
	var needed: GuardStance.Id = other.get_stance_for(
		zone, other.get_zone_place(zone), kind
	)
	if sight.is_guarding:
		return 1.0 if needed == sight.stance else 0.1
	return _their_blocking * _their_stances[needed]


## An overhead only goes for the upper body and an underhand only for the legs.
func _goes_for(kind: int, zone: int) -> bool:
	match kind:
		AttackBook.Kind.OVERHEAD:
			return zone == BodyZone.Id.HEAD
		AttackBook.Kind.UNDERHAND:
			return BodyZone.LEGS.has(zone)
	return true


## Overheads and underhands do the most where they belong.
func _suits(kind: int, _zone: int) -> float:
	match kind:
		AttackBook.Kind.OVERHEAD:
			return 1.1
		AttackBook.Kind.UNDERHAND:
			return 1.2
	return 1.0


func _on_landed(landed: Blow, _outcome: Vitals.Outcome, _was_blocked: bool) -> void:
	if landed.attacker != body:
		return
	match landed.result:
		Blow.Result.HIT:
			_in_a_row += 1
			if _keeps_combo():
				return
			if landed.kind == AttackBook.Kind.KICK:
				_follow_kick()
				return
			if _in_a_row < longest_series and randf() < follow_up_share:
				_plan = Plan.GO_IN
				return
			_step_out()
		Blow.Result.BROKE_GUARD:
			if not _keeps_combo():
				_follow_kick()
		_:
			_their_blocking = lerpf(_their_blocking, 1.0, 0.25)
			_step_out()


## Decides whether to go on with the combo that just hit.
func _keeps_combo() -> bool:
	_goes_on = body.combo.get_next() >= 0 and randf() < combo_share * _traits.offense
	if _goes_on:
		_target = TARGETS.pick_random()
		_plan = Plan.GO_IN
	return _goes_on


## Whoever is kicked can do nothing for a moment, which is the time for a combo.
func _follow_kick() -> void:
	_plan = Plan.GO_IN
	_next_blow = NO_BLOW
	_punishes = randf() < riposte_share * _traits.offense + 0.3


func _on_struck(landed: Blow, _outcome: Vitals.Outcome, _was_blocked: bool) -> void:
	_watched = null
	_goes_on = false
	if landed.result in [Blow.Result.BLOCKED, Blow.Result.PARRIED]:
		_blocks_in_a_row += 1
		_since_block = 0.0
		if body.combo.is_after_block() and randf() < counter_share * _traits.offense:
			_target = TARGETS.pick_random()
			_counter_in = randf_range(COUNTERS_IN.x, COUNTERS_IN.y)
	elif landed.kind == AttackBook.Kind.KICK and randf() < kick_back_share * _traits.offense:
		var window: Vector2 = body.rules.kick_back_window
		_kick_back_in = randf_range(window.x + 0.02, window.y - 0.03)
	match landed.result:
		Blow.Result.PARRIED:
			_punishes = true
			_next_blow = NO_BLOW
		Blow.Result.BLOCKED:
			if randf() < riposte_share * _traits.offense:
				_punishes = true
				_plan = Plan.GO_IN
				_next_blow = NO_BLOW
		_:
			_blocks_in_a_row = 0
			_drop_guard(GUARD_MOOD.y)
			_step_out()


func _step_out() -> void:
	_in_a_row = 0
	_plan = Plan.BACK_OFF
	_next_blow = NO_BLOW
	_hops = randf() < mobility * 0.35
	_wait = _pick_pause()


func _is_striking() -> bool:
	var clip: ActionClip = body.character.get_action()
	return clip != null and clip.strikes()


func _place() -> Vector2:
	return body.character.global_position


## A place in front of it, for the mouse while it blocks.
func _front() -> float:
	return _place().x + signf(other.character.global_position.x - _place().x) * 30.0


func _target_place(sight: Sight) -> Vector2:
	# The part itself is where it is now, but it is as late as the rest.
	var lag: Vector2 = other.character.global_position - sight.place
	var zone: int = _target if other.vitals.has(_target) else BodyZone.Id.TORSO
	return other.get_zone_place(zone) - lag + Vector2(0.0, _error)


func _height_of(point: Vector2, ground: Vector2 = Vector2.INF) -> float:
	var from: Vector2 = _place() if ground == Vector2.INF else ground
	return clampf((from.y - point.y) / body.get_size(), 5.0, 95.0)


## Moves the mouse to [param goal] as fast as a hand does.
func _move_mouse(goal: Vector2, delta: float, hurry: float = 1.0) -> void:
	if mouse == Vector2.ZERO:
		mouse = goal
	mouse = mouse.move_toward(goal, hand_speed * hurry * delta)


## How far from the middle of a body the weapon of [param fighter] hits, about.
func _reach_of(fighter: FighterBody) -> float:
	var drawn: float = fighter.get_strike_reach()
	if drawn > 0.0:
		return drawn * SURE_REACH
	var length: float = 0.0
	if fighter.vitals.has(BodyZone.Id.NEAR_FOREARM):
		length = fighter.character.aim_layer.length * fighter.get_size()
	return length * 0.95 + 36.0 * fighter.get_size()


func _kick_reach() -> float:
	return KICKS_FROM * body.get_size()
