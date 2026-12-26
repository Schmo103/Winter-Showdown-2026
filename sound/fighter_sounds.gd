class_name FighterSounds
extends Node
## Everything that one fighter is heard doing. It hangs on their [FighterBody] and looks at the pose and
## the fight in every tick, after both are done, so a sound starts in the tick in which it is seen.
##
## A swing has to be loudest just before the blow lands, and it takes a while to get there. So it starts
## that much earlier, from the time that the clip has left. If the clip slows down, stops or is broken off,
## the swing follows.

const WEAPONS: Dictionary[StringName, StringName] = {
	&"sword": &"sword", &"sabre": &"sabre", &"greatsword": &"great", &"twinblade": &"twin", &"axe": &"axe",
	&"cleaver": &"cleaver", &"mace": &"mace", &"war_hammer": &"hammer", &"spear": &"spear",
	&"scythe": &"scythe", &"flail": &"flail",
}
## What these block with is wood.
const SHAFTS: Array[StringName] = [&"axe", &"war_hammer", &"spear", &"scythe", &"mace"]
const WOMEN: Array[String] = ["Huntress", "Shieldmaiden", "Storm Dancer"]
const BRUTES: Array[String] = ["Orc Warlord", "Stonebound", "Ash Drake"]
enum Throat { MAN, WOMAN, BRUTE, CRITTER, NONE }

## A swing is loudest this long before the blow lands, in seconds.
const LEADS_BY: float = 0.02
## A heavy blow is the same swing, deeper.
const HEAVY_PITCH: float = 0.86
const BREAKS_OFF: float = 0.07
## How long the attacker shouts before a blow lands, and how often anyone does.
const SHOUTS_BEFORE: float = 0.16
const SHOUTS: float = 0.35
const CRIES: float = 0.55
const CRIES_FROM: float = 7.0
const VOICE_PAUSE: float = 1.2
## More wounds than this spray.
const DEEP: float = 14.0
const LEATHER_BELOW: float = 9.0
const SLIDES_ALONG: float = 0.35
const CRACKS_BELOW: float = 0.5

## Heights over the ground, in character pixels. A foot is down when its heel is as low as it stands. It
## counts once it has been up a little.
const HEEL: Vector2 = Vector2(-3.6, 0.0)
const STANDS_AT: float = 2.45
const LIFTED: float = 2.0
const TOUCHES: float = 0.45
## Share of the way down in one tick that the next one is expected to add.
const NEXT_TICK: float = 0.6
const STEP_PAUSE: float = 0.09
const LIES_BELOW: float = 11.0
const DUCKS_BELOW: float = 27.0
const STOOD_ABOVE: float = 34.0
## How long the breath of someone who was tired takes to calm down.
const CALMS_DOWN: float = 0.6
## Slower than this nobody hears a step, and from the second one on it is as loud as it gets.
const STEP_SPEEDS: Vector2 = Vector2(15.0, 330.0)
const LAUNCHES: float = 100.0
const LANDS_FROM: float = 130.0
const LANDS_HARD: float = 700.0
const LOW: float = 0.25
const ROLLS: Array[StringName] = [&"roll", &"slide"]
const DASHES: Array[StringName] = [&"dash", &"backstep"]

var body: FighterBody

var _character: DamageableCharacter
var _mover: CharacterBody2D
var _throat: Throat = Throat.MAN
var _since_voice: float = INF
## The blow that is on its way.
var _swing: SoundBank.Clip
var _swing_of: ActionClip
var _swing_voice: Sounds.Voice
var _swing_louder: float = 0.0
var _swing_pitch: float = 1.0
var _lands_at: float = 0.0
var _shouts: bool = false
## A roll or dash that has not moved yet.
var _dodge: ActionClip
## For each foot, how high it was, and whether it was up since its last step.
var _heights: PackedFloat32Array = [0.0, 0.0]
var _was_up: Array[bool] = [false, false]
var _since_step: float = INF
var _stood: bool = true
var _was_on_floor: bool = true
var _fell_at: float = 0.0
var _last_climb_time: float = 0.0
var _climb: ActionClip
var _wing: Node2D
var _wing_at: float = 0.0
var _wing_rose: bool = false
var _cracked: int = 0
var _was_low: bool = false
var _locked_on: FighterBody
var _breath: Sounds.Voice
var _was_tired: bool = false
var _was_placed: Vector2


func _init(of: FighterBody) -> void:
	body = of
	# After everything has moved and every blow of the tick has landed.
	process_physics_priority = 40


func _ready() -> void:
	_character = body.character
	_mover = body.get_parent() as CharacterBody2D
	_character.action_started.connect(_on_action_started)
	body.was_hit.connect(_on_was_hit)
	body.died.connect(_on_died)
	body.restored.connect(_start_over)
	body.clashed.connect(_on_clashed)
	body.hit_stone.connect(_on_hit_stone)
	if _character.get_rig_root() != null:
		_start_over()


func _start_over() -> void:
	_break_off(BREAKS_OFF)
	_throat = _find_throat()
	_cracked = 0
	_was_low = false
	_was_up = [false, false]
	_was_tired = false
	_since_step = 0.0
	_was_on_floor = true
	_stood = true
	_wing = null
	for bone: StringName in _character.get_bone_names():
		if String(bone).contains("wing"):
			_wing = _character.get_bone(bone)


func _physics_process(delta: float) -> void:
	if Sounds.main == null or body.vitals == null or _character.get_rig_root() == null:
		return
	_since_voice += delta
	_since_step += delta
	if body.is_dead():
		_break_off(BREAKS_OFF)
		_calm_down(BREAKS_OFF)
		return
	_step_swing(delta)
	var place: Vector2 = _character.global_position
	if place.distance_to(_was_placed) > 80.0:
		# Someone who is put somewhere else did not walk there.
		_was_up = [false, false]
		_was_on_floor = _mover.is_on_floor()
	_was_placed = place
	_step_dodge()
	_step_fall()
	_step_climb(delta)
	_step_floor(delta)
	_step_feet()
	_step_wing()
	_step_breath()
	_step_player()


## Plays one of [param key] where [param bone] is.
func _play(key: StringName, louder: float = 0.0, option: String = "") -> void:
	Sounds.main.play(key, _middle(), louder, option)


func _middle() -> Vector2:
	return _character.global_position + Vector2(0.0, -50.0 * body.get_size())


# ---- Swings

func _on_action_started(clip: ActionClip) -> void:
	_break_off(BREAKS_OFF)
	_dodge = clip if clip.id in ROLLS or clip.id in DASHES else null
	if Sounds.main == null or not clip.strikes() or body.rules.attacks.find_finisher(clip) != null:
		return
	var kind: AttackBook.Kind = body.rules.attacks.kind_of(clip)
	var is_heavy: bool = AttackBook.is_heavy(kind)
	var drawn: DrawnBlow = body.rules.attacks.find_drawn(clip)
	_lands_at = clip.strike_from + FighterBody.LANDS_AFTER
	if drawn != null:
		_lands_at = drawn.lands_at + clip.strike_from - drawn.clip.strike_from
	var key: StringName = &"sw_fists"
	if clip.strikes_with == ActionClip.Striker.WEAPON:
		key = StringName("sw_" + get_weapon())
	_swing_pitch = HEAVY_PITCH if is_heavy else 1.0
	_swing_louder = 1.5 if is_heavy else -4.0 if kind == AttackBook.Kind.KICK else -1.0
	var most: float = (_time_left(clip) - LEADS_BY) * _swing_pitch
	_swing = Sounds.main.bank.pick(key, "", most)
	_swing_of = clip
	_shouts = is_heavy and randf() < SHOUTS


func _time_left(clip: ActionClip) -> float:
	return (_lands_at - _character.get_action_time()) / clip.speed


func _step_swing(delta: float) -> void:
	if _swing_of == null:
		return
	if _character.get_action() != _swing_of or _character.recoil.is_stopped():
		_break_off(BREAKS_OFF)
		return
	var left: float = _time_left(_swing_of)
	if _shouts and left <= SHOUTS_BEFORE:
		_shouts = false
		_shout()
	if _swing == null:
		if left < -delta:
			_swing_voice = null
			_swing_of = null
		return
	var to_peak: float = left - LEADS_BY
	var takes: float = _swing.at / _swing_pitch
	if to_peak <= takes:
		var skipped: float = maxf(takes - to_peak, 0.0) * _swing_pitch
		_swing_voice = Sounds.main.play_at(_swing, _middle(), _swing_louder, skipped, _swing_pitch)
		_swing = null


## Ends the swing over [param seconds], if it has not landed yet.
func _break_off(seconds: float) -> void:
	if _swing_voice != null:
		_swing_voice.fade(seconds)
	_swing_voice = null
	_swing = null
	_swing_of = null
	_shouts = false


# ---- Blows

## Returns what the weapon is called in the names of the sounds.
func get_weapon() -> StringName:
	if AttackBook.is_bare(_character.definition):
		return &"fists"
	return WEAPONS.get(WeaponShape.name_of(_character.definition), &"sword")


func _on_was_hit(blow: Blow, outcome: Vitals.Outcome, was_blocked: bool) -> void:
	if Sounds.main == null:
		return
	var by: FighterSounds = of(blow.attacker)
	if _is_burned_by(blow):
		# The fire roars by itself, and nothing strikes them.
		if not was_blocked and not body.is_dead() and randf() < CRIES:
			_cry()
		return
	match blow.result:
		Blow.Result.PARRIED:
			Sounds.main.play(&"pa_parry", blow.point, 0.0, "c")
			Sounds.main.play(&"pa_parry", blow.point, 0.0, ["a", "b"].pick_random())
		Blow.Result.BROKE_GUARD:
			Sounds.main.play(&"pa_guard", blow.point)
		Blow.Result.BLOCKED:
			_play_block(blow, outcome)
		_:
			if blow.attacker == null or body.finisher == null:
				play_impact(blow, outcome)
			_play_harm(blow, outcome)
	if was_blocked and by != null:
		by._break_off(BREAKS_OFF)
	if body.is_dead():
		return
	if body.is_staggered() and blow.kind == AttackBook.Kind.KICK and body.finisher == null:
		Sounds.main.play(&"pa_stun", blow.point)
	var is_step: bool = blow.attacker != null and blow.attacker.combo.get_next() >= 0
	if is_step and not was_blocked and body.finisher == null:
		Sounds.main.play(&"fi_combo", blow.point)
	if outcome.health_lost >= CRIES_FROM and randf() < CRIES:
		_cry()


func _play_block(blow: Blow, outcome: Vitals.Outcome) -> void:
	if blow.on == Blow.On.SHIELD:
		Sounds.main.play(&"bl_shieldbreak" if outcome.armor_broke else &"bl_shield", blow.point)
		return
	var is_shaft: bool = WeaponShape.name_of(_character.definition) in SHAFTS
	Sounds.main.play(&"bl_wood" if is_shaft else &"bl_weapon", blow.point)


## Returns whether [param blow] is the fire of a dragon.
func _is_burned_by(blow: Blow) -> bool:
	return blow.attacker is DragonBody and blow.blunt > blow.cut


## Plays what [param blow] hits: armor, or what is under it.
func play_impact(blow: Blow, outcome: Vitals.Outcome) -> void:
	var is_blunt: bool = blow.blunt > maxf(blow.cut, blow.stab)
	if outcome.stopped > 0.0:
		_play_armor(blow, is_blunt, -4.0 if outcome.health_lost > outcome.stopped else 0.0)
	if outcome.health_lost < 1.0:
		return
	var louder: float = clampf(outcome.health_lost * 0.15 - 2.0, -4.0, 1.5)
	if outcome.stopped > outcome.health_lost:
		louder -= 6.0
	if not body.bleeds:
		# Nothing but bones.
		Sounds.main.play(&"d_bones", blow.point, louder - 8.0, "c")
		return
	play_wound(blow, louder, is_blunt)


## Plays what [param blow] is struck with, in flesh.
static func play_wound(blow: Blow, louder: float, is_blunt: bool) -> void:
	var by: FighterSounds = of(blow.attacker)
	var with: StringName = by.get_weapon() if by != null else &"sword"
	if blow.attacker is DragonBody:
		with = &"great"
	elif blow.kind == AttackBook.Kind.KICK:
		with = &"kick"
	elif blow.clip != null and blow.clip.strikes_with != ActionClip.Striker.WEAPON:
		with = &"fists"
	if not Gore.has_blood() and not is_blunt:
		# Nothing wet, only that it landed.
		Sounds.main.play(&"ar_leather", blow.point, louder + 2.0)
		return
	Sounds.main.play(StringName("hit_" + with), blow.point, louder)


func _play_armor(blow: Blow, is_blunt: bool, louder: float) -> void:
	var strength: float = _character.armor_strengths[blow.zone]
	if strength < LEATHER_BELOW:
		Sounds.main.play(&"ar_leather", blow.point, louder)
	elif is_blunt:
		Sounds.main.play(&"ar_blunt", blow.point, louder)
	elif not _character.has_plates(blow.zone):
		Sounds.main.play(&"ar_mail", blow.point, louder)
	elif blow.directness() < SLIDES_ALONG:
		Sounds.main.play(&"pa_glance", blow.point, louder + 3.0)
	else:
		Sounds.main.play(&"ar_cut", blow.point, louder)


## Plays what a blow breaks: armor, limbs and lives.
func _play_harm(blow: Blow, outcome: Vitals.Outcome) -> void:
	var zone: int = blow.zone
	if outcome.armor_broke:
		Sounds.main.play(&"ar_break", blow.point)
	elif outcome.stopped > 0.0 and _cracked & (1 << zone) == 0:
		if body.vitals.armor[zone] < maxf(_character.armor_strengths[zone], 1.0) * CRACKS_BELOW:
			_cracked |= 1 << zone
			Sounds.main.play(&"ar_crack", blow.point)
	if not body.bleeds:
		if outcome.severed and not outcome.died:
			Sounds.main.play(&"d_bones", blow.point, -3.0, "b")
	elif outcome.severed and Gore.cuts_off_limbs():
		Sounds.main.play(&"go_head" if zone == BodyZone.Id.HEAD else &"go_limb", blow.point)
	elif Gore.has_blood() and outcome.health_lost >= DEEP:
		Sounds.main.play(&"go_splat", blow.point)


func _on_clashed(place: Vector2) -> void:
	_break_off(BREAKS_OFF)
	# Both hear it, once is enough.
	var ahead: Vector2 = _character.global_position
	if Sounds.main != null and ahead.x <= place.x:
		Sounds.main.play(&"pa_clash", place)


func _on_hit_stone(blow: Blow) -> void:
	if Sounds.main != null:
		_break_off(BREAKS_OFF)
		Sounds.main.play(&"pa_ground", blow.point)


func _on_died() -> void:
	_break_off(BREAKS_OFF)
	if Sounds.main == null:
		return
	if not body.bleeds:
		_play(&"d_bones")
		return
	# In a crowd not everyone gets a drum of their own.
	var is_one_of_many: bool = _mover is WaveEnemy and not (_mover as WaveEnemy).kind.is_boss
	_play(&"go_death", -10.0 if is_one_of_many else 0.0)
	match _throat:
		Throat.MAN:
			_play(&"vo_deathm")
		Throat.WOMAN:
			_play(&"vo_deathf")
		Throat.BRUTE:
			_play(&"vo_brute", 0.0, "a")
		Throat.CRITTER:
			_play(&"vo_critter")


# ---- Voices

func _find_throat() -> Throat:
	if not body.bleeds:
		return Throat.NONE
	if not _character.has_human_body():
		return Throat.CRITTER
	var definition: CharacterDefinition = _character.definition
	var look: String = definition.get_meta(CharacterRecipe.LOOK, definition.display_name)
	if _mover is WaveEnemy and (_mover as WaveEnemy).kind != null and (_mover as WaveEnemy).kind.is_boss:
		return Throat.BRUTE
	if look in WOMEN:
		return Throat.WOMAN
	return Throat.BRUTE if look in BRUTES else Throat.MAN


func _shout() -> void:
	if _throat == Throat.WOMAN:
		_speak(&"vo_effortf")
	elif _throat == Throat.BRUTE:
		_speak(&"vo_brute")
	elif _throat == Throat.CRITTER:
		_speak(&"vo_critter")


func _cry() -> void:
	match _throat:
		Throat.WOMAN:
			_speak(&"vo_painf")
		Throat.MAN:
			_speak(&"vo_painm")
		Throat.BRUTE:
			_speak(&"vo_brute")
		Throat.CRITTER:
			_speak(&"vo_critter")


func _speak(key: StringName) -> void:
	if _since_voice >= VOICE_PAUSE:
		_since_voice = 0.0
		_play(key)


# ---- Feet and body

## A roll is heard as the body goes down, a dash as it shoots off.
func _step_dodge() -> void:
	if _dodge == null:
		return
	if _character.get_action() != _dodge:
		_dodge = null
	elif _dodge.id in ROLLS:
		if _height_of(&"spine") < DUCKS_BELOW:
			_dodge = null
			_play(&"mv_roll")
	elif absf(_mover.velocity.x) > LAUNCHES:
		_dodge = null
		_play(&"mv_dash")


## Returns how high [param bone] is over the feet, in character pixels.
func _height_of(bone: StringName) -> float:
	var node: Node2D = _character.get_bone(bone)
	if node == null:
		return STOOD_ABOVE
	return (_character.global_position.y - node.global_position.y) / body.get_size()


## Whoever is thrown on the ground is heard when the back arrives there.
func _step_fall() -> void:
	var height: float = _height_of(&"spine")
	if height > STOOD_ABOVE:
		_stood = true
	elif _stood and height <= LIES_BELOW:
		_stood = false
		var clip: ActionClip = _character.get_action()
		if clip == null or not clip.id in ROLLS:
			play_fall(_character.global_position)


## The body falls on what is at [param place].
func play_fall(place: Vector2, louder: float = 0.0) -> void:
	var key: StringName = &"go_fall"
	if Ground.is_hard(_mover, place):
		key = &"go_fallstone"
	elif is_armored():
		key = &"go_fallarmor"
	Sounds.main.play(key, place, louder)


func is_armored() -> bool:
	return body.get_burden() > SoundLevels.HEAVY_ARMOR


## Every grip and every rung. Between two steps both hands hold on.
func _step_climb(delta: float) -> void:
	var climbing: ClimbControls = (_mover as FighterController).climbing
	if climbing == null or not climbing.is_climbing():
		_climb = null
		return
	var clip: ActionClip = _character.get_action()
	if clip != _climb:
		_climb = clip
		_last_climb_time = -delta
	var time: float = _character.get_action_time()
	var is_ladder: bool = climbing.state == ClimbControls.State.LADDER
	if climbing.passes_rest(_last_climb_time, time):
		_play(&"mv_climb", 0.0, "a" if is_ladder else "b")
	_last_climb_time = time


func _step_floor(_delta: float) -> void:
	var is_on_floor: bool = _mover.is_on_floor()
	if body.finisher != null or _is_climbing():
		_was_on_floor = is_on_floor
		_fell_at = 0.0
		return
	if _was_on_floor and not is_on_floor and _mover.velocity.y < -LAUNCHES and not body.is_staggered():
		_play(&"mv_jump")
	elif is_on_floor and not _was_on_floor and _fell_at > LANDS_FROM:
		var share: float = inverse_lerp(LANDS_FROM, LANDS_HARD, _fell_at)
		_play_step(&"mv_land", lerpf(-9.0, 0.0, clampf(share, 0.0, 1.0)))
		_was_up = [false, false]
	_was_on_floor = is_on_floor
	_fell_at = _mover.velocity.y


func _is_climbing() -> bool:
	return (_mover as FighterController).is_climbing()


func _step_feet() -> void:
	var size: float = body.get_size()
	var is_down: bool = _mover.is_on_floor() and not _is_climbing() and _stood
	is_down = is_down and _character.is_visible_in_tree()
	for index: int in 2:
		var bone: Node2D = _character.get_bone(&"foot_front" if index == 0 else &"foot_back")
		if bone == null:
			continue
		var side: float = _character.get_facing()
		var turn: float = bone.global_rotation if side > 0.0 else -bone.global_rotation
		var heel: Vector2 = HEEL.rotated(clampf(wrapf(turn, -PI, PI), -1.2, 1.2))
		var place: Vector2 = bone.global_position - _character.global_position
		var ground: float = 0.0
		if _mover.is_on_floor():
			var normal: Vector2 = _mover.get_floor_normal()
			ground = -normal.x / maxf(-normal.y, 0.3) * -place.x
		var height: float = (ground - place.y) / size - STANDS_AT - maxf(heel.y, 0.0)
		var falls: float = maxf(_heights[index] - height, 0.0)
		_heights[index] = height
		if height > LIFTED:
			_was_up[index] = true
		elif _was_up[index] and height - falls * NEXT_TICK <= TOUCHES:
			_was_up[index] = false
			if is_down:
				_take_step()


func _take_step() -> void:
	if _since_step < STEP_PAUSE:
		return
	var speed: float = absf(_mover.velocity.x)
	var share: float = clampf(inverse_lerp(STEP_SPEEDS.x, STEP_SPEEDS.y, speed), 0.0, 1.0)
	_since_step = 0.0
	_play_step(&"mv_snow", lerpf(-7.0, 0.0, share))


## Plays a step or a landing on whatever the fighter stands on, with the armor they wear.
func _play_step(key: StringName, louder: float) -> void:
	var place: Vector2 = _character.global_position
	if Ground.is_hard(_mover, place):
		Sounds.main.play(&"mv_stone", place, louder)
	if key != &"mv_snow" or not Ground.is_hard(_mover, place):
		Sounds.main.play(key, place, louder)
	if is_armored():
		Sounds.main.play(&"mv_armor", place, louder)


## Each beat is heard as the wing starts down.
func _step_wing() -> void:
	if _wing == null or _mover.is_on_floor():
		return
	var at: float = _wing.global_position.y - _character.global_position.y
	at += _wing.global_transform.y.normalized().y * 20.0
	if at < _wing_at - 0.3:
		_wing_rose = true
	elif at > _wing_at + 0.3 and _wing_rose:
		_wing_rose = false
		_play(&"mv_wings")
	_wing_at = at


## Whoever runs out of stamina pants until they have caught their breath.
func _step_breath() -> void:
	var is_tired: bool = body.is_winded() and _throat in [Throat.MAN, Throat.WOMAN, Throat.BRUTE]
	if is_tired and not _was_tired and not _mover is WaveEnemy:
		_breath = Sounds.main.play(&"mv_breath", _middle())
	elif _was_tired and not is_tired:
		_calm_down(CALMS_DOWN)
	_was_tired = is_tired


func _calm_down(seconds: float) -> void:
	if _breath != null:
		_breath.fade(seconds)
	_breath = null


# ---- What only players hear about themselves

func _step_player() -> void:
	if _mover.get_node_or_null(^"Device") == null:
		return
	var is_low: bool = body.vitals.health < body.get_most_health() * LOW
	if is_low and not _was_low:
		Sounds.main.tell(&"mo_low")
	_was_low = is_low
	if body.lock.target != _locked_on:
		_locked_on = body.lock.target
		if _locked_on != null:
			Sounds.main.tell(&"mo_lock")


## Returns the sounds of [param fighter], or null.
static func of(fighter: FighterBody) -> FighterSounds:
	if fighter == null or not is_instance_valid(fighter):
		return null
	for child: Node in fighter.get_children(true):
		if child is FighterSounds:
			return child
	return null
