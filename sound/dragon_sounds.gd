class_name DragonSounds
extends Node
## Everything that a [Dragon] is heard doing. It looks at what the dragon does in every tick, after it has moved.

## The jaws open this long after it has started to roar, and what is left of the roar fades when they close.
const ROARS_AFTER: float = 0.34 * Dragon.ROARS_FOR
const ROAR_ENDS: float = 0.88 * Dragon.ROARS_FOR
const ROAR_FADES: float = 0.7
const FIRE_FADES: float = 0.3
const BREAKS_OFF: float = 0.1
## The jaws are shut this long after it has started to bite.
const SHUTS_AFTER: float = Dragon.SHUTS_AT * Dragon.BITES_FOR + 0.12
## The claws are lowest at this share of a swoop.
const LOWEST_AT: float = 0.5
## It pants this long after it has landed.
const PANTS_AFTER: float = 0.35
## When it dies on the ground, its body is down this long after that.
const DROPS_AFTER: float = 0.28
## A wing that beats less than this is not heard.
const LEAST_BEAT: float = 0.3
const WING: StringName = &"wing_near_3"
const WING_LENGTH: float = 20.0

var _dragon: Dragon
var _state: Dragon.State = Dragon.State.AWAY
## What goes on only as long as it does the same thing.
var _voice: Sounds.Voice
## The bite or the rush of air that comes next, and the last one that has started.
var _next: SoundBank.Clip
var _started: Sounds.Voice
var _has_roared: bool = false
var _pants_in: float = 0.0
var _was_flying: bool = false
var _has_fallen: bool = false
var _wing_at: float = 0.0
var _wing_rose: bool = false


func _init(of: Dragon) -> void:
	_dragon = of
	process_physics_priority = 41


func _ready() -> void:
	_dragon.body.was_hit.connect(_on_was_hit)


func _physics_process(delta: float) -> void:
	if Sounds.main == null or _dragon.state == Dragon.State.AWAY:
		_state = _dragon.state
		return
	if _dragon.state != _state:
		var before: Dragon.State = _state
		_state = _dragon.state
		_begin(before)
	match _state:
		Dragon.State.ROARS:
			if not _has_roared and _dragon._age >= ROARS_AFTER:
				_has_roared = true
				_voice = _play(&"d_roar")
			elif _dragon._age >= ROAR_ENDS:
				_hush(ROAR_FADES)
		Dragon.State.SWOOPS:
			_lead_up_to(_dragon._swoop_time * LOWEST_AT - _dragon._age)
		Dragon.State.SNAPS:
			_lead_up_to(_dragon.get_snap_left() + SHUTS_AFTER)
		Dragon.State.BITES:
			_lead_up_to(SHUTS_AFTER - _dragon._age)
		Dragon.State.RESTS:
			_pants_in -= delta
			if _pants_in <= 0.0:
				var breath: SoundBank.Clip = Sounds.main.bank.pick(&"d_pant")
				_pants_in = breath.length
				_voice = Sounds.main.play_at(breath, _get_head(), 0.0, 0.0, 1.0)
		Dragon.State.DIES:
			_step_fall()
	_step_wing()


## It does something else now than it did [param before].
func _begin(before: Dragon.State) -> void:
	_hush(FIRE_FADES if before == Dragon.State.BREATHES else BREAKS_OFF)
	if _state != Dragon.State.BITES:
		_next = null
	match _state:
		Dragon.State.ROARS:
			_has_roared = false
		Dragon.State.KINDLES:
			_voice = _play(&"d_draw")
		Dragon.State.BREATHES:
			_voice = _play(&"d_fire")
		Dragon.State.AIMS:
			_play(&"d_screech")
		Dragon.State.SWOOPS:
			_next = Sounds.main.bank.pick(&"d_rush")
		Dragon.State.RESTS:
			if before == Dragon.State.LANDS:
				Sounds.main.play(&"d_land", _dragon.global_position)
			_pants_in = PANTS_AFTER
		Dragon.State.SNAPS:
			_next = Sounds.main.bank.pick(&"d_bite")
		Dragon.State.DIES:
			if _started != null:
				_started.fade(BREAKS_OFF)
			_play(&"d_die")
			_was_flying = not _dragon.is_on_floor()
			_has_fallen = false


func _hush(seconds: float) -> void:
	if _voice != null:
		_voice.fade(seconds)
	_voice = null


func _play(key: StringName, louder: float = 0.0) -> Sounds.Voice:
	return Sounds.main.play(key, _get_head(), louder)


func _get_head() -> Vector2:
	return _dragon.character.get_bone(&"head").global_position


## Starts what comes next so that it is loudest in [param left] seconds.
func _lead_up_to(left: float) -> void:
	if _next != null and left <= _next.at:
		_started = Sounds.main.play_at(_next, _get_head(), 0.0, maxf(_next.at - left, 0.0), 1.0)
		_next = null


func _step_fall() -> void:
	if _has_fallen or not _dragon.is_on_floor():
		return
	if _was_flying or _dragon._age >= DROPS_AFTER:
		_has_fallen = true
		Sounds.main.play(&"d_fall", _dragon.global_position)


## Each beat is heard as the wing starts down.
func _step_wing() -> void:
	var posture: DragonPosture = _dragon._posture
	var beat: float = posture.beat * (1.0 - posture.fold) * (1.0 - posture.perch) * (1.0 - posture.limp)
	var tip: Vector2 = _dragon.character.get_bone(WING).to_global(Vector2(WING_LENGTH, 0.0))
	var at: float = tip.y - _dragon.global_position.y
	if at < _wing_at - 0.3:
		_wing_rose = true
	elif at > _wing_at + 0.3 and _wing_rose:
		_wing_rose = false
		if beat >= LEAST_BEAT:
			Sounds.main.play(&"d_wings", _dragon.global_position, linear_to_db(minf(beat, 1.0)))
	_wing_at = at


func _on_was_hit(blow: Blow, outcome: Vitals.Outcome, _was_blocked: bool) -> void:
	if Sounds.main == null or outcome.health_lost < 1.0:
		return
	var louder: float = clampf(outcome.health_lost * 0.15 - 2.0, -4.0, 1.5)
	FighterSounds.play_wound(blow, louder, blow.blunt > maxf(blow.cut, blow.stab))
	if Gore.has_blood() and outcome.health_lost >= FighterSounds.DEEP:
		Sounds.main.play(&"go_splat", blow.point)
