class_name FinisherPlay
extends Node2D
## Plays a [Finisher] on two real fighters.
##
## First the attacker winds up while the opponent is still free, but short of time. At [member
## Finisher.catches_at] it is decided once whether it gets them: they can be too far away, roll, or hold the
## right block. If it does, both are led until the opponent has been thrown. With nobody there the attacker
## does all of it alone, so that it can be practiced.
##
## Each [FinisherCue] calls the method of its act, see [constant ACTS]. Places in their settings are:
## [codeblock]
## Vector2(x, y)  pixels ahead of where the attacker started, and up or down. The distance to the opponent
##                counts as drawn, however far away they really are.
## "a", "v"       the feet of the attacker and of the victim
## "a.hand", "a.far", "a.foot", "a.near_foot", "a.head", "a.neck", "a.mouth", "a.chest", "a.belly", "a.legs"
## "a.tip", "a.edge", "a.middle"  along the weapon, "a.haft" where its chain begins
## "wolf.mouth", "wolf.back"  of the [SpiritWolf], if it was called
## "tag:name"     a thing that flies, by its tag
## [/codeblock]

## Emitted for each hit as it lands, with how far the thing that hits is from the body, for tests.
signal struck(settings: Dictionary, gap: float)

enum Phase { WINDS_UP, HAS_THEM, ALONE, MISSED }

## What cues can do, by their act.
const ACTS: Dictionary[StringName, StringName] = {
	&"play": &"_play_clip", &"hit": &"_hit", &"appear": &"_appear", &"show": &"_show", &"grab": &"_grab",
	&"drop": &"_drop", &"throw": &"_drop", &"freeze": &"_freeze", &"things": &"_add_things",
	&"stroke": &"_add_stroke", &"bolt": &"_add_bolts", &"chain": &"_add_chain", &"ghost": &"_leave_ghost",
	&"trail": &"_start_trail", &"stream": &"_start_stream", &"fly_to": &"_fly_to", &"remove": &"_remove",
	&"order": &"_order", &"tint": &"_tint_streak", &"color": &"_color",
	&"weapon": &"_show_weapon", &"pause": &"_pause",
	&"wolf": &"_call_wolf",
}
## How much further the attacker slides than drawn to get to the opponent, in pixels per second.
const SLIDES: float = 150.0
## Someone who is this far behind the attacker can still be hit, as they are right at each other.
const BEHIND: float = 14.0
## Higher or lower than this, in pixels, they are out of reach.
const HEIGHT: float = 60.0
## How long the attacker swings on after a miss.
const MISSES_FOR: float = 0.3
## How long the opponent lies on the ground, and how long they can fall at the most.
const LIES_FOR: float = 0.3
const FALLS_FOR: float = 2.5
const FRONT: int = 14
const BACK: int = -1
## Heights of the parts of someone who is not there, in pixels.
const HEIGHTS: Dictionary[String, float] = {
	"": 0.0, "head": -88.0, "neck": -78.0, "mouth": -84.0, "chest": -64.0, "belly": -50.0, "legs": -24.0,
}
const LETS_GO: Array[StringName] = [&"throw", &"drop"]
const PLAIN_STREAK: Color = Color.WHITE

var finisher: Finisher
var phase: Phase = Phase.WINDS_UP
var attacker: LedFighter
## Whom it is for, or null.
var victim: LedFighter

var _kind: AttackBook.Kind = AttackBook.Kind.THRUST
var _opening: ActionClip
## The share of its damage that it does.
var _share: float = 1.0
var _time: float = 0.0
## How much later the clip that is playing began than the finisher, in its time.
var _starts: float = 0.0
var _next: int = 0
var _paused: float = 0.0
## The way the attacker looked at the start.
var _side: float = 1.0
## Pixels per drawn pixel.
var _unit: float = 1.0
## Where the drawing starts, and where the opponent is in it.
var _from: Vector2
var _spot: Vector2
var _is_from_fixed: bool = false
var _is_too_far: bool = false
var _missed_for: float = 0.0
## What holds the opponent, the settings of the act "grab".
var _hold: Dictionary = {}
## The blow that they will die of as soon as they are let go.
var _fatal: Blow
var _land_clip: ActionClip
var _since_thrown: float = -1.0
var _lies_for: float = LIES_FOR
var _since_landed: float = -1.0
var _trails: Array[Dictionary] = []
var _streams: Array[Dictionary] = []
var _ticks: int = 0
var _front: FinisherEffects = FinisherEffects.new()
var _back: FinisherEffects = FinisherEffects.new()
var _ghosts: FinisherGhosts = FinisherGhosts.new()
var _wolf: SpiritWolf


## Starts [param with], whose first clip [param by] plays already as [param opening]. [param at] is whom it is
## for, or null. It does [param share] of its damage.
static func start(
	with: Finisher, opening: ActionClip, by: FighterBody, at: FighterBody, share: float = 1.0
) -> FinisherPlay:
	var play: FinisherPlay = FinisherPlay.new()
	play.finisher = with
	play._opening = opening
	play._share = share
	play._kind = by.rules.attacks.kind_of(opening)
	play.attacker = LedFighter.new(by)
	if at != null:
		play.victim = LedFighter.new(at)
	by.get_parent().get_parent().add_child(play)
	return play


func _ready() -> void:
	process_physics_priority = 5
	top_level = true
	_side = attacker.side
	_unit = attacker.character.get_leg_length() * attacker.body.get_size() / finisher.drawn_leg
	_from = attacker.place()
	_spot = _find_spot()
	# A link leaves out the beginning.
	_starts = finisher.clip.length - _opening.length
	_time = _starts + attacker.character.get_action_time()
	for effects: FinisherEffects in [_front, _back]:
		effects.unit = _unit
		add_child(effects)
	_front.z_index = FRONT
	_back.z_index = BACK
	add_child(_ghosts)
	attacker.body.restored.connect(_let_go_of_all)
	attacker.body.died.connect(_let_go_of_all)
	attacker.take(self)


func _exit_tree() -> void:
	attacker.give_back()
	_release_victim()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(attacker.body) or victim != null and not is_instance_valid(victim.body):
		queue_free()
		return
	_ticks += 1
	_step_effects(delta)
	if _paused > 0.0:
		_paused -= delta
		return
	var pace: float = finisher.hurry if phase == Phase.WINDS_UP else 1.0
	_time += delta * pace
	if phase == Phase.WINDS_UP:
		_follow_victim()
		if victim != null and finisher.frees_at > 0.0 and _time >= finisher.frees_at:
			victim.body.come_to()
	if _wolf != null:
		_wolf.step(delta * pace, phase == Phase.HAS_THEM)
	_run_cues()
	_step_fighters(delta, pace)
	_show_wolf()
	_step_added()
	_step_end(delta)


## Returns in how many seconds it gets them, or INF if that is over.
func get_time_left() -> float:
	return (finisher.catches_at - _time) / finisher.hurry if phase == Phase.WINDS_UP else INF


func is_led_by(body: FighterBody) -> bool:
	return attacker.body == body


## Returns whether nothing can stop it any more.
func has_them() -> bool:
	return phase == Phase.HAS_THEM


## Returns the only stance that stops it: the one for the last button of the combo, or for a light blow the one
## for the part of the body that it goes for.
func get_stance() -> GuardStance.Id:
	if AttackBook.is_heavy(_kind):
		return GuardStance.against(_kind)
	if finisher.zone == BodyZone.Id.HEAD:
		return GuardStance.Id.HIGH
	return GuardStance.Id.LOW if BodyZone.is_leg(finisher.zone) else GuardStance.Id.MID


## Ends it because the attacker was hit before it got anyone.
func break_off() -> void:
	_fade()
	attacker.give_back()


# ---- Who goes where

func _find_spot() -> Vector2:
	if victim != null:
		return victim.place()
	return _from + Vector2(finisher.starts_at * _unit * _side, 0.0)


## Until it is decided, the drawing is fitted to where the two are now.
func _follow_victim() -> void:
	if not _is_from_fixed:
		var gone: float = 0.0
		if attacker.character.get_action() == _opening:
			gone = DrawnBlow.travel(_opening, 0.0, attacker.character.get_action_time())
		_from.x = attacker.place().x - gone * _leg() * _side
		if not attacker.character.is_action_airborne():
			_from.y = attacker.place().y
	_spot = _find_spot()


## Pixels in a hundredth of the attacker's leg.
func _leg() -> float:
	return attacker.character.get_leg_length() * attacker.body.get_size() / 100.0


## Returns how far the attacker has to slide in this tick so that the drawn distance is right when it lands.
func _find_slide(delta: float, pace: float) -> float:
	if phase != Phase.WINDS_UP or finisher.finds_them or victim == null:
		return 0.0
	var left: float = finisher.catches_at - _time
	if left <= 0.0:
		return 0.0
	var now: float = attacker.character.get_action_time()
	var to_go: float = DrawnBlow.travel(_opening, now, finisher.catches_at - _starts) * _leg()
	var gap: float = (victim.place().x - attacker.place().x) * _side
	var missing: float = gap - _find_drawn_gap() * _unit - to_go
	var most: float = SLIDES * delta
	return clampf(missing * delta * pace / left, -most, most) * _side


## Returns how far apart the two are in the drawing when it lands.
func _find_drawn_gap() -> float:
	var way: float = DrawnBlow.travel(finisher.clip, 0.0, finisher.catches_at)
	return finisher.starts_at - way * finisher.drawn_leg / 100.0


func _step_fighters(delta: float, pace: float) -> void:
	if attacker.is_led:
		attacker.step(delta * pace, _find_slide(delta, pace))
	if victim == null or not victim.is_led:
		return
	if _hold.is_empty():
		victim.step(delta)
		return
	var is_lifted: bool = _hold.get("lifts", false)
	victim.hang(delta, is_lifted)
	var way: Vector2 = find_place(_hold.by) - find_place(_hold.part)
	way += _turn(_hold.get("shift", Vector2.ZERO)) * _unit
	victim.pull(way * float(_hold.get("firmly", 1.0)), is_lifted)


## Decides whether it gets them.
func _decide() -> void:
	_follow_victim()
	_is_from_fixed = true
	if victim == null:
		phase = Phase.ALONE
		return
	if not _can_get():
		_miss()
		return
	if _is_stopped():
		return
	phase = Phase.HAS_THEM
	var gap: float = _find_drawn_gap()
	if gap > 40.0:
		var real: float = (_spot.x - attacker.place().x) * _side
		attacker.stretch = clampf(real / (gap * _unit), 0.4, 1.5)
	victim.take(self)
	victim.stretch = 0.0
	attacker.body.pass_through(victim.body)
	victim.body.died.connect(_release_victim)
	victim.body.restored.connect(_on_victim_restored)


func _can_get() -> bool:
	if _is_too_far or not victim.body.can_be_hit() or victim.body.finisher != null:
		return false
	var gap: Vector2 = victim.place() - attacker.place()
	# The attacker can be in the air right now.
	if absf(_spot.y - _from.y) > HEIGHT * _unit * (2.0 if finisher.finds_them else 1.0):
		return false
	if finisher.jumped_at > 0.0 and _from.y - _spot.y > finisher.jumped_at * _unit:
		return false
	# Whoever has come from somewhere else is beside them now.
	var ahead: float = absf(gap.x) if finisher.finds_them else gap.x * _side
	var most: float = finisher.reach
	if not finisher.finds_them:
		most += _find_drawn_gap() - finisher.starts_at
	return ahead > -BEHIND * _unit and ahead <= most * _unit


## Returns whether they block it. Then the attacker pays for it like for every other blow.
func _is_stopped() -> bool:
	if victim.body.is_guarding() and victim.body.stance == get_stance() and finisher.finds_them:
		# They look over their shoulder just in time.
		victim.face(attacker.place().x - victim.place().x)
	var blow: Blow = _make_blow({"share": 1.0, "zone": finisher.zone, "type": "blunt"})
	if not victim.body.will_block(blow):
		return false
	var clip: ActionClip = attacker.character.get_action()
	blow.on = victim.body.get_guard_side()
	blow.push = victim.body.rules.hit_push
	blow.point = victim.place() + Vector2(
		victim.side * FighterBody.GUARD_FRONT * victim.body.get_size(),
		victim.body.get_zone_place(finisher.zone).y - victim.place().y
	)
	_fade()
	attacker.give_back()
	victim.body.take(blow)
	if blow.result == Blow.Result.PARRIED:
		attacker.body.be_parried(victim.body, 1.0)
	elif clip != null:
		attacker.body.lose_control(clip, 1.0, victim.body)
	victim = null
	return true


func _miss() -> void:
	phase = Phase.MISSED
	_fade(true)
	victim = null


## Ends the show. If it [param missed], what was thrown flies on past them.
func _fade(missed: bool = false) -> void:
	phase = Phase.MISSED
	_next = finisher.cues.size()
	_trails.clear()
	_streams.clear()
	_front.fade(missed, _from.y - 8.0 * _unit)
	_back.fade(missed, _from.y - 8.0 * _unit)
	if _wolf != null:
		_wolf.leave()
	attacker.character.visible = true
	attacker.character.show_weapon_again()


func _step_end(delta: float) -> void:
	if phase == Phase.MISSED and attacker.is_led:
		_missed_for += delta
		if _missed_for >= MISSES_FOR:
			attacker.give_back()
			attacker.body.miss_with(finisher.zone)
	elif attacker.is_led and _time >= finisher.ends_at:
		attacker.give_back()
	_step_landing(delta)
	var is_over: bool = _next >= finisher.cues.size() and not attacker.is_led
	is_over = is_over and (victim == null or not victim.is_led) and _streams.is_empty()
	if is_over and _wolf == null and _front.is_empty() and _back.is_empty() and _ghosts.is_empty():
		queue_free()


## Whoever was thrown lies on the ground for a moment and gets up again.
func _step_landing(delta: float) -> void:
	if victim == null or not victim.is_led or _since_thrown < 0.0 or victim.body.is_dead():
		return
	_since_thrown += delta
	if victim.has_landed and _since_landed < 0.0:
		_since_landed = 0.0
		if _land_clip != null:
			victim.play(_land_clip)
		var place: Vector2 = victim.place()
		_puff(place, 7)
	if _since_landed >= 0.0:
		_since_landed += delta
	if _since_landed >= _lies_for or _since_thrown >= FALLS_FOR:
		var is_face_down: bool = _land_clip != null and _land_clip.keys[-1].spin > 0.0
		var lies: bool = _land_clip != null and _since_landed >= 0.0
		var body: FighterBody = victim.body
		_release_victim()
		if lies:
			body.rise(is_face_down)


func _puff(place: Vector2, count: int) -> void:
	for index: int in count:
		var thing: FinisherEffects.Thing = FinisherEffects.Thing.new()
		thing.picture = "dust"
		thing.place = place + Vector2(randf_range(-14.0, 14.0), -3.0) * _unit
		thing.speed = Vector2(randf_range(-60.0, 60.0), randf_range(-50.0, -10.0)) * _unit
		thing.gravity = 60.0
		thing.drag = 3.0
		thing.angle = randf() * TAU
		thing.sizes = Vector2.ONE * randf_range(22.0, 42.0)
		thing.life = randf_range(0.3, 0.55)
		_front.add_thing(thing)


func _release_victim() -> void:
	if victim == null or not is_instance_valid(victim.body):
		return
	if victim.is_led:
		victim.give_back()
	_hold = {}
	if _fatal != null:
		var blow: Blow = _fatal
		_fatal = null
		victim.body.perish(blow)


func _let_go_of_all() -> void:
	_fade()
	attacker.give_back()
	_release_victim()
	victim = null


func _on_victim_restored() -> void:
	_fatal = null
	_let_go_of_all()


# ---- The cues

func _run_cues() -> void:
	while _paused <= 0.0:
		var is_due: bool = _next < finisher.cues.size() and finisher.cues[_next].time <= _time
		if phase == Phase.WINDS_UP and _time >= finisher.catches_at:
			if not is_due or finisher.cues[_next].time >= finisher.catches_at:
				_decide()
				continue
		if not is_due:
			return
		var cue: FinisherCue = finisher.cues[_next]
		_next += 1
		call(ACTS[cue.act], cue.settings)


## Returns who [param settings] are about, or null if there is nobody to do anything with.
func _who(settings: Dictionary, otherwise: String = "a") -> LedFighter:
	if settings.get("who", otherwise) == "a":
		return attacker
	return victim if victim != null and victim.is_led else null


## Turns [param way], drawn to the right, to where the attacker looks.
func _turn(way: Vector2) -> Vector2:
	return Vector2(way.x * attacker.side, way.y)


## who, clip, side: 1 is the way the attacker looked at the start.
func _play_clip(settings: Dictionary) -> void:
	var who: LedFighter = _who(settings)
	if who == null or who == attacker and settings.clip == finisher.clip:
		return
	if settings.has("side"):
		who.face(float(settings.side) * _side)
	who.play(settings.clip)


## The attacker is somewhere else at once: "ahead" of the opponent, or behind them if that is below 0, looking
## to "side".
func _appear(settings: Dictionary) -> void:
	_is_from_fixed = true
	var side: float = float(settings.side) * _side
	var way: float = float(settings.ahead) * _side * _unit
	var most: float = finisher.reach * _unit
	if absf(_spot.x - _from.x) > most:
		_spot = _from + Vector2(most * _side, 0.0)
		_is_too_far = true
	if victim != null:
		attacker.body.pass_through(victim.body)
	if not attacker.appear(_spot, way, HEIGHT * _unit):
		# No room there. The other side has some.
		if attacker.appear(_spot, -way, HEIGHT * _unit):
			side = -side
	attacker.face(side)
	attacker.character.appear_at_once()


func _show(settings: Dictionary) -> void:
	attacker.character.visible = settings.on


## by, part, clip, lifts, shift, firmly: a part of the opponent stays where something of the attacker is.
func _grab(settings: Dictionary) -> void:
	var who: LedFighter = _who(settings, "v")
	if who == null:
		return
	_hold = settings
	who.speed = Vector2.ZERO
	if settings.has("clip"):
		who.face(-attacker.side)
		who.play(settings.clip)


func _drop(settings: Dictionary) -> void:
	_throw(settings)
	if settings.get("who", "v") == "a":
		return
	_hold = {}
	if _fatal != null:
		_release_victim()


## Returns whether the opponent is still thrown or dropped later. Until then they do not fall over dead.
func _will_let_go() -> bool:
	for index: int in range(_next, finisher.cues.size()):
		var cue: FinisherCue = finisher.cues[index]
		if cue.act in LETS_GO and cue.settings.get("who", "v") == "v":
			return true
	return false


## who, speed, clip, land, lies, back: throws the opponent, who shows "clip" in the air and "land" on the ground,
## where they stay for "lies" seconds.
func _throw(settings: Dictionary) -> void:
	var who: LedFighter = _who(settings, "v")
	if who == null:
		return
	if settings.has("clip"):
		who.face(attacker.side if settings.get("back", false) else -attacker.side)
		who.play(settings.clip)
	if settings.has("speed"):
		who.throw(_turn(settings.speed) * _unit)
	if settings.has("land"):
		_land_clip = settings.land
		_lies_for = settings.get("lies", LIES_FOR)
		_since_thrown = 0.0


func _freeze(settings: Dictionary) -> void:
	var who: LedFighter = _who(settings, "v")
	if who != null:
		who.frozen = settings.time


func _pause(settings: Dictionary) -> void:
	_paused = maxf(_paused, settings.time)


## by, zone, at, share, type, way, stop, last, and everything of "throw": what hits the opponent and where, its
## share of the damage, "cut", "stab" or "blunt", and how long everything stands still.
func _hit(settings: Dictionary) -> void:
	if victim == null or not victim.is_led:
		return
	var blow: Blow = _make_blow(settings)
	struck.emit(settings, _find_gap(settings))
	if settings.has("speed"):
		_hold = {}
	var is_last: bool = settings.get("last", false)
	var goes_on: bool = _will_let_go()
	var is_end: bool = victim.body.suffer(blow, finisher.title if is_last else "", is_last and not goes_on)
	if is_last and is_end and goes_on:
		_fatal = blow
	if is_last and not goes_on:
		# Whatever the cues say, nobody is held after this.
		_since_thrown = 0.0
	if victim == null or victim.body.is_dead():
		return
	_throw(settings)
	_paused = maxf(_paused, settings.get("stop", 0.05))


func _make_blow(settings: Dictionary) -> Blow:
	var body: FighterBody = attacker.body
	var known: AttackSet = body.rules.attacks.find_set(body.character.definition)
	var weapon: WeaponDamage = _find_weapon()
	var power: float = body.rules.kind_damage[AttackBook.Kind.OVERHEAD] * body.rules.finisher_damage
	power *= known.power * finisher.power * _share * float(settings.share)
	# It takes as much wherever it lands.
	power /= body.rules.health_shares[int(settings.zone)]
	var damage: float = (maxf(weapon.cut, weapon.stab) + weapon.blunt) * power
	var blow: Blow = Blow.new()
	blow.attacker = body
	blow.clip = attacker.character.get_action()
	blow.kind = _kind
	blow.stopped_by = get_stance()
	blow.zone = settings.zone
	blow.point = victim.body.get_zone_place(blow.zone)
	if settings.has("at"):
		blow.point = find_place(settings.at)
	blow.direction = _turn(settings.get("way", Vector2.RIGHT)).normalized()
	blow.normal = -blow.direction
	blow.along = blow.direction
	blow.speed = body.rules.reference_speed
	blow.push = 180.0
	match settings.get("type", "cut"):
		"cut":
			blow.cut = damage
		"stab":
			blow.stab = damage
		_:
			blow.blunt = damage
	return blow


## Everything that is held counts, also for a kick.
func _find_weapon() -> WeaponDamage:
	var rules: CombatRules = attacker.body.rules
	var definition: CharacterDefinition = attacker.character.definition
	if AttackBook.is_bare(definition):
		return rules.unarmed
	return rules.weapons.get(WeaponShape.name_of(definition), rules.unarmed)


func _color(settings: Dictionary) -> void:
	var who: LedFighter = _who(settings, "v")
	if who != null:
		who.character.modulate = settings.color


func _tint_streak(settings: Dictionary) -> void:
	attacker.character.tint_streak(settings.color)


## Who is in front of the other.
func _order(settings: Dictionary) -> void:
	attacker.mover.z_index = settings.get("a", 0)
	if victim != null and is_instance_valid(victim.mover):
		victim.mover.z_index = settings.get("v", 0)


## on, chain: hides the weapon while it flies, or only the chain of a flail.
func _show_weapon(settings: Dictionary) -> void:
	if settings.on:
		attacker.character.show_weapon_again()
	else:
		attacker.character.hide_weapon(settings.get("chain", false))


# ---- Things and magic

## picture, at, count, and how they look and move, see [FinisherEffects.Thing]. "spread" is how far beside the
## place they can be, "stir" how much their speeds differ, "every" how long one comes after the other, "row" how
## far one is from the next, "vary" how much their sizes differ.
func _add_things(settings: Dictionary) -> void:
	var count: int = settings.get("count", 1)
	for index: int in count:
		var thing: FinisherEffects.Thing = FinisherEffects.Thing.new()
		_place_thing(thing, settings, index, count)
		(_back if settings.get("behind", false) else _front).add_thing(thing)


func _place_thing(
	thing: FinisherEffects.Thing, settings: Dictionary, index: int, count: int
) -> void:
	var spread: Vector2 = settings.get("spread", Vector2.ZERO)
	var stir: float = settings.get("stir", 0.0)
	var shift: Vector2 = _turn(settings.get("shift", Vector2.ZERO))
	var beside: Vector2 = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * spread
	thing.picture = settings.picture
	if not Gore.has_blood() or phase == Phase.ALONE:
		thing.picture = settings.get("clean", settings.picture)
	thing.tag = settings.get("tag", "")
	thing.place = find_place(settings.at) + (shift + beside) * _unit
	thing.place.x += float(settings.get("row", 0.0)) * index * _side * _unit * _find_stretch()
	thing.speed = _turn(settings.get("speed", Vector2.ZERO)) * _unit
	thing.speed += Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * stir * _unit
	thing.angle = float(settings.get("angle", 0.0)) * attacker.side
	thing.angle += randf_range(-1.0, 1.0) * float(settings.get("tumble", 0.0))
	thing.turning = float(settings.get("turning", 0.0)) * attacker.side
	thing.flips = attacker.side < 0.0
	var vary: float = settings.get("vary", 0.0)
	thing.sizes = settings.get("sizes", Vector2.ONE) * randf_range(1.0 - vary, 1.0 + vary)
	thing.delay = float(settings.get("delay", 0.0)) + index * float(settings.get("every", 0.0))
	for known: String in ["gravity", "drag", "life", "rate", "frame", "grows", "shrinks", "fades", "rises", "color"]:
		if settings.has(known):
			thing.set(known, settings[known])
	thing.gravity *= _unit
	if settings.get("any_frame", false):
		thing.frame = randi() % FinisherArt.count_frames(thing.picture)
	if settings.has("floor"):
		thing.floor_at = _find_ground(thing.place.x) + float(settings.floor) * _unit
	if settings.has("arm"):
		_turn_with_arm(thing, settings.arm)
	if settings.has("circles"):
		_circle(thing, settings, TAU * index / count)
	elif settings.has("follows"):
		var target: String = settings.follows
		thing.follows = func() -> Vector2: return find_place(target) + shift * _unit


## Keeps [param thing] in line with a forearm.
func _turn_with_arm(thing: FinisherEffects.Thing, arm: String) -> void:
	var bone: Node2D = attacker.character.get_bone(&"forearm_back" if arm == "far" else &"forearm_front")
	var side: float = attacker.side
	thing.turns_with = func() -> float:
		var way: Vector2 = bone.to_global(Vector2(0.0, 10.0)) - bone.global_position
		return way.angle() + (PI if side < 0.0 else 0.0)


## Lets [param thing] go around the place that it follows, "circles" pixels away and "circling" radians per
## second fast.
func _circle(thing: FinisherEffects.Thing, settings: Dictionary, begins: float) -> void:
	var far: Vector2 = Vector2(settings.circles, float(settings.circles) * 0.45) * _unit
	var turning: float = settings.circling
	var target: String = settings.follows
	var first: float = begins + float(settings.get("phase", 0.0))
	thing.follows = func() -> Vector2:
		return find_place(target) + Vector2.from_angle(first + thing.age * turning) * far


## at, degrees, length, or from and to: a stroke of the brush. width, life, color.
func _add_stroke(settings: Dictionary) -> void:
	var stroke: FinisherEffects.Stroke = FinisherEffects.Stroke.new()
	if settings.has("at"):
		var angle: float = deg_to_rad(settings.degrees)
		var half: Vector2 = _turn(Vector2.from_angle(angle)) * float(settings.length) * _unit
		stroke.from = find_place(settings.at) - half
		stroke.to = find_place(settings.at) + half
	else:
		stroke.from = find_place(settings.from)
		stroke.to = find_place(settings.to)
	stroke.width = settings.width
	stroke.life = settings.life
	stroke.color = settings.color
	_front.add_stroke(stroke)


func _add_bolts(settings: Dictionary) -> void:
	for index: int in settings.get("count", 1):
		var bolt: FinisherEffects.Bolt = FinisherEffects.Bolt.new()
		bolt.from = _make_finder(settings.from)
		bolt.to = _make_finder(settings.to)
		bolt.width = settings.width
		bolt.wild = settings.wild
		bolt.life = settings.life
		bolt.delay = index * 0.04
		_front.add_bolt(bolt)


func _add_chain(settings: Dictionary) -> void:
	var chain: FinisherEffects.Chain = FinisherEffects.Chain.new()
	chain.from = _make_finder(settings.from)
	chain.to = _make_finder(settings.to)
	chain.sag = settings.sag
	chain.life = settings.life
	_front.add_chain(chain)


func _make_finder(place: Variant) -> Callable:
	return func() -> Vector2: return find_place(place)


## tag, to, time, shift, stays: something that is there flies to a place, however that moves.
func _fly_to(settings: Dictionary) -> void:
	for effects: FinisherEffects in [_front, _back]:
		var thing: FinisherEffects.Thing = effects.find_thing(settings.tag)
		if thing == null:
			continue
		var from: Vector2 = thing.place
		var begins: float = thing.age
		var time: float = settings.time
		var shift: Vector2 = _turn(settings.get("shift", Vector2.ZERO)) * _unit
		thing.speed = Vector2.ZERO
		thing.gravity = 0.0
		thing.life = minf(thing.life, thing.age + time + maxf(settings.get("stays", 0.0), 0.25))
		# Something that flies level goes over whoever ducks and under whoever jumps.
		var height: float = _from.y + HEIGHTS.chest * _unit if settings.get("level", false) else NAN
		thing.follows = func() -> Vector2:
			var share: float = clampf((thing.age - begins) / time, 0.0, 1.0)
			var goal: Vector2 = find_place(settings.to) + shift
			return from.lerp(goal if is_nan(height) else Vector2(goal.x, height), share)


## Calls the [SpiritWolf], which knows by itself what to do and when.
func _call_wolf(_settings: Dictionary) -> void:
	_wolf = SpiritWolf.new()
	_wolf.side = _side
	_wolf.unit = _unit
	_wolf.stepped.connect(_puff.bind(3))
	add_child(_wolf)
	_wolf.begin(_time, find_place)


func _show_wolf() -> void:
	if _wolf == null:
		return
	_wolf.show_pose()
	if _wolf.is_over():
		_wolf.queue_free()
		_wolf = null


func _remove(settings: Dictionary) -> void:
	_front.remove(settings.tag)
	_back.remove(settings.tag)


## who, color, strength, real, mode, life, shift, speed, order: see [method FinisherGhosts.leave].
func _leave_ghost(settings: Dictionary) -> void:
	var who: LedFighter = _who(settings)
	if who == null:
		return
	_ghosts.leave(
		who.character,
		who.body.get_size(),
		settings.color,
		settings.get("strength", 0.75),
		settings.get("real", 0.0),
		settings.get("mode", 0),
		settings.life,
		_turn(settings.get("shift", Vector2.ZERO)) * _unit,
		_turn(settings.get("speed", Vector2.ZERO)) * _unit,
		settings.get("order", BACK)
	)


## time, every, ghost: leaves a ghost every so many ticks.
func _start_trail(settings: Dictionary) -> void:
	_trails.append({"until": _time + float(settings.time), "every": settings.every, "what": settings.ghost})


## time, every, things: adds things every so many ticks.
func _start_stream(settings: Dictionary) -> void:
	_streams.append({"until": _time + float(settings.time), "every": settings.every, "what": settings.things})


func _step_added() -> void:
	for trail: Dictionary in _trails:
		if _ticks % int(trail.every) == 0:
			_leave_ghost(trail.what)
	for stream: Dictionary in _streams:
		if _ticks % int(stream.every) == 0:
			_add_things(stream.what)
	_trails = _trails.filter(func(trail: Dictionary) -> bool: return trail.until > _time)
	_streams = _streams.filter(func(stream: Dictionary) -> bool: return stream.until > _time)


func _step_effects(delta: float) -> void:
	_front.step(delta)
	_back.step(delta)
	_ghosts.step(delta)


# ---- Places

## Returns how much further away the opponent is than drawn.
func _find_stretch() -> float:
	return absf(_spot.x - _from.x) / (finisher.starts_at * _unit)


func _find_ground(x: float) -> float:
	var share: float = clampf(inverse_lerp(_from.x, _spot.x, x), 0.0, 1.0) if _spot.x != _from.x else 0.0
	return lerpf(_from.y, _spot.y, share)


## Returns where [param place] is in world space, see the top.
func find_place(place: Variant) -> Vector2:
	if place is Vector2:
		var ahead: float = place.x * _unit
		var drawn: float = finisher.starts_at * _unit
		var x: float = _from.x + ahead * _side
		if ahead > drawn:
			x = _spot.x + (ahead - drawn) * _side
		elif ahead > 0.0:
			x = lerpf(_from.x, _spot.x, ahead / drawn)
		return Vector2(x, _find_ground(x) + place.y * _unit)
	var name: String = place
	if name.begins_with("tag:"):
		for effects: FinisherEffects in [_front, _back]:
			var thing: FinisherEffects.Thing = effects.find_thing(name.substr(4))
			if thing != null:
				return thing.place
		return _spot
	if name.begins_with("wolf"):
		if _wolf == null:
			return _spot
		return _wolf.get_mouth() if name == "wolf.mouth" else _wolf.get_back(randf())
	var part: String = name.get_slice(".", 1) if name.contains(".") else ""
	if name.begins_with("a"):
		return _place_on(attacker, part)
	if victim == null or not is_instance_valid(victim.body):
		return _spot + Vector2(0.0, HEIGHTS.get(part, 0.0) * _unit)
	return _place_on(victim, part)


func _place_on(who: LedFighter, part: String) -> Vector2:
	var character: DamageableCharacter = who.character
	match part:
		"":
			return who.place()
		"hand":
			return character.get_bone(&"forearm_front").to_global(Vector2(0.0, 17.0))
		"far":
			return character.get_bone(&"forearm_back").to_global(Vector2(0.0, 17.0))
		"foot":
			return character.get_bone(&"foot_back").global_position
		"near_foot":
			return character.get_bone(&"foot_front").global_position
		"head":
			return character.get_bone(&"head").to_global(Vector2(0.0, -6.0))
		"neck":
			return character.get_bone(&"head").global_position
		"mouth":
			return character.get_bone(&"head").to_global(Vector2(6.0, -3.0))
		"chest":
			return character.get_bone(&"spine").to_global(Vector2(0.0, -15.0))
		"belly":
			return character.get_bone(&"spine").to_global(Vector2(0.0, -4.0))
		"legs":
			return character.get_bone(&"shin_front").global_position
	if part == "haft":
		var whole: PackedVector2Array = character.get_weapon_line()
		return whole[1] if whole.size() > 1 else _place_on(who, "hand")
	var line: PackedVector2Array = _find_blade(character)
	if line.size() < 2:
		return _place_on(who, "hand")
	return line[0].lerp(line[1], {"tip": 1.0, "edge": 0.78}.get(part, 0.55))


func _find_blade(character: DamageableCharacter) -> PackedVector2Array:
	if character.get_action() != null:
		var lines: Array[PackedVector2Array] = character.get_blade_lines()
		if not lines.is_empty():
			return lines[0]
	return character.get_weapon_line()


## Returns how far what hits is from the body, 0 or less if it touches.
func _find_gap(settings: Dictionary) -> float:
	var by: String = settings.get("by", "blade")
	var line: PackedVector2Array = _find_blade(attacker.character) if by == "blade" else PackedVector2Array()
	if line.size() < 2:
		var place: Vector2 = find_place("a.hand" if by == "blade" else by)
		line = [place, place + Vector2(0.1, 0.0)]
	var least: float = INF
	for zone: BodyZone in BodyZone.all():
		var other: PackedVector2Array = victim.body.get_zone_line(zone)
		if other.size() < 2:
			continue
		var near: PackedVector2Array = Geometry2D.get_closest_points_between_segments(
			line[0], line[1], other[0], other[1]
		)
		least = minf(least, near[0].distance_to(near[1]) - zone.radius * victim.body.get_size())
	return least - float(settings.get("wide", 0.0)) * _unit
