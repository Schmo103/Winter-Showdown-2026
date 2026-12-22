class_name FighterBrain
extends Node
## Decides what a fighter that nobody plays does. It only says what a player could: which way
## to walk, where the mouse is, whether to hold the block, and which button to press.
##
## It sees its opponent a moment late, as people do, and aims by moving its mouse at a limited
## speed and a little off. It looks for parts of the body that the opponent's block leaves
## open, remembers how high they usually block and strike, punishes blows that missed or were
## parried, and answers blows with a block, a parry or a step back.

## What it does about a blow that it sees coming.
enum Answer { NONE, BLOCK, PARRY, STEP_BACK }
## What it is up to when nothing is coming.
enum Plan { WATCH, GO_IN, BACK_OFF }

const NO_BLOW: int = -1
## Nearer than this it makes room before it strikes, in character pixels.
const CLOSEST: float = 30.0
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
	var guard_height: float
	## Can do nothing: parried, kicked open, or lying down.
	var is_helpless: bool
	var is_untouchable: bool


## How well it picks its blows, times its parries and sees through a block. 0 is a beginner.
@export_range(0.0, 1.0, 0.01) var skill: float = 0.75
## How long it takes to see what the opponent does.
@export_range(0.0, 1.0, 0.01, "suffix:s") var reaction_time: float = 0.1
## How far off its mouse is on average, and how fast it moves it.
@export_range(0.0, 100.0, 0.5, "suffix:px") var aim_error: float = 4.0
@export_range(50.0, 5000.0, 10.0, "suffix:px/s") var hand_speed: float = 650.0
@export_group("Attacking")
## The least and the most time between two attacks.
@export var attack_pause: Vector2 = Vector2(0.35, 1.0)
## How long it holds a blow back, ready to strike. It does not when it punishes a mistake.
@export_range(0.0, 1.0, 0.01, "suffix:s") var tell: float = 0.1
## How often it goes on with another blow after one that hit, and how many in a row at most.
@export_range(0.0, 1.0, 0.01) var follow_up_share: float = 0.6
@export var longest_series: int = 3
## How often it aims somewhere else at the last moment when it sees a block in the way.
@export_range(0.0, 1.0, 0.01) var feint_share: float = 0.5
@export_group("Defending")
## How often it blocks, parries and steps back from a blow, when it attacks and when it
## defends itself. What is missing to 1 is how often it does nothing.
@export var attacker_answers: Vector3 = Vector3(0.45, 0.1, 0.2)
@export var defender_answers: Vector3 = Vector3(0.58, 0.2, 0.1)
## How far its block is off, up or down, on average.
@export_range(0.0, 100.0, 0.5, "suffix:px") var block_error: float = 8.0
## How often it steps back from a kick that it sees.
@export_range(0.0, 1.0, 0.01) var dodge_kick_share: float = 0.65
## How often it strikes back after a block. After a parry it always does.
@export_range(0.0, 1.0, 0.01) var riposte_share: float = 0.5
## Shares of its stamina at which it backs off to rest, and comes back.
@export var rest_shares: Vector2 = Vector2(0.25, 0.65)

## What it wants now. [Dummy] reads these every tick.
var walk: float = 0.0
var mouse: Vector2 = Vector2.ZERO
var blocks: bool = false
var steps_back: bool = false
## An [enum AttackBook.Kind], or [constant NO_BLOW].
var blow: int = NO_BLOW

var body: FighterBody
var other: FighterBody
## True to go for the opponent, false to only defend itself and strike back.
var is_attacker: bool = false

var _seen: Array[Sight] = []
var _time: float = 0.0
var _plan: Plan = Plan.WATCH
var _wait: float = 0.6
## The next blow: which one, at which part, and how high that is now.
var _next_blow: int = NO_BLOW
var _target: int = BodyZone.Id.TORSO
var _error: float = 0.0
var _last_blow: int = NO_BLOW
var _in_a_row: int = 0
var _checked_aim: bool = false
## The blow of the opponent that it answers.
var _watched: ActionClip
var _watched_time: float = 0.0
var _answer: Answer = Answer.NONE
var _punishes: bool = false
var _is_resting: bool = false
## How often the opponent blocks, how high, and how high they usually strike.
var _their_blocking: float = 0.3
var _their_guard: float = 62.0
var _their_aim: float = 62.0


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
	_let_go()


## Listens to what happens to both fighters.
func meet(me: FighterBody, opponent: FighterBody) -> void:
	body = me
	other = opponent
	body.was_hit.connect(_on_struck)
	if other != null:
		other.was_hit.connect(_on_landed)


## Decides for this tick. [param energy] is its share of stamina left, or 0 out of breath.
func think(delta: float, energy: float) -> void:
	_let_go()
	if other == null or other.is_dead() or other.vitals == null:
		_seen.clear()
		return
	var sight: Sight = _look(delta)
	_learn(sight, delta)
	_wait -= delta
	_time += delta
	if energy <= rest_shares.x:
		_is_resting = true
	elif energy >= rest_shares.y:
		_is_resting = false
	var gap: float = absf(sight.place.x - _place().x)
	if absf(sight.place.y - _place().y) > 70.0 * body.get_size():
		_move_mouse(sight.place - Vector2(0.0, 60.0), delta)
		return
	if _is_striking():
		_guide_blow(sight, delta)
		return
	_notice_blow(sight)
	if _watched != null and gap < _reach_of(other) + 25.0 and _answer != Answer.NONE:
		_do_answer(sight, delta)
		return
	if _can_punish(sight, gap):
		_go_for(sight, gap, delta)
		return
	_punishes = false
	if _is_resting:
		_keep_away(sight, gap, 50.0, delta)
	elif is_attacker or _plan == Plan.GO_IN:
		_attack(sight, gap, delta)
	else:
		_hold_ground(sight, gap, delta)


## Returns whether it holds the blow that is playing back for a moment.
func wants_tell() -> bool:
	return not _punishes and _in_a_row == 0


func _let_go() -> void:
	walk = 0.0
	blocks = false
	steps_back = false
	blow = NO_BLOW


## Remembers what the opponent does now and returns what they did a moment ago.
func _look(delta: float) -> Sight:
	var now: Sight = Sight.new()
	var character: DamageableCharacter = other.character
	now.place = character.global_position
	now.look = character.motion.look_target
	if not character.motion.has_look_target:
		now.look = now.place - Vector2(0.0, _their_aim)
	now.clip = character.get_action()
	now.clip_time = character.get_action_time()
	now.is_guarding = other.is_guarding()
	now.guard_height = other.guard_height
	now.is_untouchable = other.is_down() and other.down <= 0.0
	now.is_helpless = not now.is_untouchable and (other.is_staggered() or other.is_down())
	_seen.append(now)
	var late: int = roundi(reaction_time / delta)
	while _seen.size() > late + 1:
		_seen.remove_at(0)
	return _seen[0]


func _learn(sight: Sight, delta: float) -> void:
	if sight.clip == null and not sight.is_guarding:
		_their_blocking = lerpf(_their_blocking, 0.0, delta * 0.15)
	if sight.is_guarding:
		_their_blocking = lerpf(_their_blocking, 1.0, delta * 0.5)
		_their_guard = lerpf(_their_guard, sight.guard_height, delta * 1.5)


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
	if body.rules.attacks.kind_of(clip) == AttackBook.Kind.KICK:
		_answer = Answer.STEP_BACK if randf() < dodge_kick_share else Answer.NONE
		return
	_their_aim = lerpf(_their_aim, _height_of(sight.look), 0.35)
	var shares: Vector3 = attacker_answers if is_attacker else defender_answers
	var luck: float = randf()
	_answer = Answer.NONE
	if luck < shares.x:
		_answer = Answer.BLOCK
	elif luck < shares.x + shares.y:
		_answer = Answer.PARRY
	elif luck < shares.x + shares.y + shares.z:
		_answer = Answer.STEP_BACK


func _do_answer(sight: Sight, delta: float) -> void:
	# Blocks go where the opponent aims, on the part of the body that is nearest to it.
	var spot: Vector2 = body.nearest_to(sight.look) + Vector2(0.0, _error)
	_move_mouse(Vector2(_front(), spot.y), delta, 1.6)
	match _answer:
		Answer.BLOCK:
			blocks = true
		Answer.PARRY:
			# It knows the blow, so it can tell when it will land.
			var lands_in: float = (_watched.strike_from - _watched_time) / _watched.speed
			blocks = lands_in - reaction_time < lerpf(-0.05, 0.03, skill)
		Answer.STEP_BACK:
			steps_back = true
			walk = -1.0


## Keeps its block up near an opponent and lets them come.
func _hold_ground(sight: Sight, gap: float, delta: float) -> void:
	var reach: float = _reach_of(other)
	_move_mouse(Vector2(_front(), _place().y - _guess_height()), delta)
	if sight.is_untouchable:
		walk = -1.0 if gap < reach else 0.0
		return
	blocks = gap < reach + 30.0
	if gap < _kick_reach():
		# Too near for a kick to be seen in time.
		walk = -1.0


## Stays [param room] away from where the opponent can reach.
func _keep_away(_sight: Sight, gap: float, room: float, delta: float) -> void:
	var reach: float = _reach_of(other)
	_move_mouse(Vector2(_front(), _place().y - _guess_height()), delta)
	blocks = gap < reach + 5.0
	if gap < reach + room:
		walk = -1.0


## Where it expects the next blow, when it does not see one.
func _guess_height() -> float:
	return _their_aim + sin(_time * 1.1) * 9.0


func _attack(sight: Sight, gap: float, delta: float) -> void:
	var near: float = _reach_of(other) + 16.0
	match _plan:
		Plan.BACK_OFF:
			_keep_away(sight, gap, 20.0, delta)
			if _wait <= 0.0 or gap >= near + 4.0:
				_plan = Plan.WATCH
		Plan.WATCH:
			_move_mouse(Vector2(_front(), _place().y - _guess_height()), delta)
			blocks = gap < near and not sight.is_untouchable
			if gap > near + 10.0:
				walk = 1.0
			elif gap < near - 14.0 or sight.is_untouchable:
				walk = -0.6
			if _wait <= 0.0 and not sight.is_untouchable:
				_plan = Plan.GO_IN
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
		return
	if gap < CLOSEST * body.get_size() and not _punishes:
		# Chest to chest there is no room to swing.
		walk = -1.0
		return
	blow = _next_blow
	_last_blow = _next_blow
	_next_blow = NO_BLOW
	_checked_aim = false
	_plan = Plan.WATCH if is_attacker else Plan.BACK_OFF
	_wait = randf_range(attack_pause.x, attack_pause.y)


## Moves the mouse with the target while a blow is on its way. Seeing a block there, it may
## still go for something else.
func _guide_blow(sight: Sight, delta: float) -> void:
	var clip: ActionClip = body.character.get_action()
	var is_early: bool = body.character.get_action_time() < clip.strike_from * 0.9
	var is_kick: bool = body.rules.attacks.kind_of(clip) == AttackBook.Kind.KICK
	if is_early and not is_kick and not _checked_aim and sight.is_guarding:
		_checked_aim = true
		if _blocked_share(sight, _target) > 0.5 and randf() < feint_share:
			_target = _least_covered(sight)
	_move_mouse(_target_place(sight), delta, 1.3)


## Returns whether the opponent is open and near enough to get there in time.
func _can_punish(sight: Sight, gap: float) -> bool:
	if sight.is_untouchable or _is_resting:
		return false
	var is_open: bool = sight.is_helpless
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
	return lerpf(0.02, 0.3, skill)


## Weighs every blow at every part of the body and takes the one that promises the most.
func _choose(sight: Sight, gap: float) -> void:
	var rules: CombatRules = body.rules
	var best: float = -INF
	_error = randfn(0.0, aim_error)
	for kind: int in BLOWS:
		if rules.attacks.find_attack(body.character.definition, kind) == null:
			continue
		for zone: int in TARGETS:
			if not other.vitals.has(zone):
				continue
			var worth: float = rules.kind_damage[kind] * rules.health_shares[zone]
			if other.vitals.armor[zone] > 0.0:
				worth *= 1.0 - 0.6 * rules.kind_stopped[kind]
			worth *= 1.0 - 0.9 * _blocked_share(sight, zone)
			worth *= _suits(kind, zone)
			if kind == AttackBook.Kind.OVERHEAD and _punishes:
				worth *= 1.15
			if kind == _last_blow:
				worth *= 0.7
			worth *= randf_range(skill * 0.6, 1.0)
			if worth > best:
				best = worth
				_next_blow = kind
				_target = zone
	if rules.attacks.find_attack(body.character.definition, AttackBook.Kind.KICK) == null:
		return
	# A kick opens a block and knocks down who does not block, so it is worth it even though
	# it hardly hurts. It is no use on someone who is open already.
	var kick: float = 0.5 + 0.55 * (1.0 if sight.is_guarding else _their_blocking * 0.5)
	if _last_blow == AttackBook.Kind.KICK or _punishes:
		kick *= 0.15
	if gap > _reach_of(body) + 30.0:
		kick *= 0.8
	if best == -INF or kick * randf_range(skill * 0.6, 1.0) > best:
		_next_blow = AttackBook.Kind.KICK
		_target = BodyZone.Id.TORSO


## Returns how likely a block is in the way of a blow at [param zone].
func _blocked_share(sight: Sight, zone: int) -> float:
	if sight.is_helpless:
		return 0.0
	var room: float = body.rules.weapon_cover
	if other.get_guard_side() == Blow.On.SHIELD:
		room = body.rules.shield_cover
	var height: float = _height_of(other.get_zone_place(zone), sight.place)
	if sight.is_guarding:
		return 1.0 if absf(height - sight.guard_height) < room + 3.0 else 0.15
	return _their_blocking * (0.8 if absf(height - _their_guard) < room else 0.3)


func _least_covered(sight: Sight) -> int:
	var best: int = _target
	var most: float = -INF
	for zone: int in TARGETS:
		if not other.vitals.has(zone):
			continue
		var away: float = absf(
			_height_of(other.get_zone_place(zone), sight.place) - sight.guard_height
		)
		if away > most:
			most = away
			best = zone
	return best


## An overhead comes down on the head and an underhand comes up from the legs.
func _suits(kind: int, zone: int) -> float:
	var is_low: bool = BodyZone.LEGS.has(zone)
	match kind:
		AttackBook.Kind.OVERHEAD:
			return 0.6 if is_low else 1.1
		AttackBook.Kind.UNDERHAND:
			return 1.2 if is_low else 0.85
	return 1.0


func _on_landed(landed: Blow, _outcome: Vitals.Outcome, _was_blocked: bool) -> void:
	if landed.attacker != body:
		return
	match landed.result:
		Blow.Result.HIT:
			_in_a_row += 1
			if _in_a_row < longest_series and randf() < follow_up_share:
				_plan = Plan.GO_IN
				return
			_step_out()
		Blow.Result.BROKE_GUARD:
			_punishes = true
			_plan = Plan.GO_IN
			_next_blow = NO_BLOW
		_:
			_their_blocking = lerpf(_their_blocking, 1.0, 0.25)
			_step_out()


func _on_struck(landed: Blow, _outcome: Vitals.Outcome, _was_blocked: bool) -> void:
	_watched = null
	match landed.result:
		Blow.Result.PARRIED:
			_punishes = true
			_next_blow = NO_BLOW
		Blow.Result.BLOCKED:
			if randf() < riposte_share:
				_plan = Plan.GO_IN
				_next_blow = NO_BLOW
		_:
			_step_out()


func _step_out() -> void:
	_in_a_row = 0
	_plan = Plan.BACK_OFF
	_next_blow = NO_BLOW
	_wait = randf_range(attack_pause.x, attack_pause.y)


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
	var line: PackedVector2Array = fighter.character.get_weapon_line()
	var length: float = 0.0
	if not line.is_empty() and fighter.vitals.has(BodyZone.Id.NEAR_FOREARM):
		length = line[0].distance_to(line[1])
	return length * 0.85 + 34.0 * fighter.get_size()


func _kick_reach() -> float:
	return 44.0 * body.get_size()
