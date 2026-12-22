class_name FighterBody
extends Node
## Makes a fighter something that can be hurt. It keeps the [Vitals], takes blows, and shows
## what they do.
##
## Put it under the [CharacterBody2D], beside a [DamageableCharacter]. [BlowFinder] finds
## what this fighter hits.

## Emitted for every blow that lands here, also those that are blocked.
signal was_hit(blow: Blow, outcome: Vitals.Outcome, was_blocked: bool)
signal died
## Emitted when the fighter is whole again.
signal restored

const GROUP: StringName = &"fighter_bodies"
const STAGGER: StringName = &"stagger"
const KNOCKDOWN: StringName = &"knockdown"
const COLLAPSE: StringName = &"collapse"
## How long a stump spurts, and how often per second.
const SPURT_TIME: float = 2.2
## How much of a fighter is seen while nothing can hit them.
const SAFE_ALPHA: float = 0.55
const SPURT_RATE: float = 2.6
## Below this share of its strength, armor shows cracks.
const CRACKS_BELOW: float = 0.5

@export var character: DamageableCharacter
@export var rules: CombatRules

var vitals: Vitals
var parry: ParryTiming = ParryTiming.new()
## Height that a block covers, in character pixels above the ground.
var guard_height: float = 0.0
## Seconds that a fighter who was knocked down can still be hit.
var down: float = 0.0
## Seconds until a fighter who was knocked down can be hit again.
var safe: float = 0.0
## Speed the blows gave the body, on top of how it moves itself.
var shove: float = 0.0

var _body: CharacterBody2D
var _splatter: Splatter
var _ragdoll: Ragdoll
## Zones that lost a limb, and how long they go on spurting.
var _spurts: Dictionary[int, float] = {}
var _spurt_time: float = 0.0
## The zone that bleeds the most, for drips.
var _open_zone: int = BodyZone.Id.TORSO
var _cracked: int = 0
## The clip that ends once the weapon has bounced back.
var _broken_off: ActionClip
var _was_guarding: bool = false


func _ready() -> void:
	add_to_group(GROUP)
	_body = get_parent() as CharacterBody2D
	character.rebuilt.connect(_start_over)
	if character.get_rig_root() != null:
		_start_over()


func _physics_process(delta: float) -> void:
	if vitals == null:
		return
	if _splatter == null:
		_splatter = Splatter.find(self)
	parry.step(delta)
	_move_guard(delta)
	_get_up(delta)
	_step_recoil(delta)
	if vitals.step(delta, rules):
		_die(Vector2.ZERO, BodyZone.Id.TORSO, get_zone_place(BodyZone.Id.TORSO))
	if shove != 0.0:
		_body.move_and_collide(Vector2(shove * delta, 0.0))
		shove = move_toward(shove, 0.0, rules.push_friction * delta)
	_show_bleeding(delta)


## Makes the fighter whole again.
func restore() -> void:
	character.restore()


func is_dead() -> bool:
	return vitals == null or vitals.is_dead()


func can_be_hit() -> bool:
	return not is_dead() and (safe <= 0.0 or down > 0.0)


## Returns whether the fighter still has what [param clip] hits with.
func can_strike(clip: ActionClip) -> bool:
	if is_dead():
		return false
	if clip.moves_shield:
		return vitals.shield > 0.0
	match clip.strikes_with:
		ActionClip.Striker.WEAPON, ActionClip.Striker.NEAR_HAND:
			return vitals.has(BodyZone.Id.NEAR_FOREARM)
		ActionClip.Striker.FAR_HAND:
			return vitals.has(BodyZone.Id.FAR_FOREARM)
	return true


## Returns the size the character is shown at.
func get_size() -> float:
	return absf(character.global_scale.x)


func get_velocity() -> Vector2:
	return _body.get_real_velocity()


## Returns the middle line of [param zone] in world space. Empty if it is gone.
func get_zone_line(zone: BodyZone) -> PackedVector2Array:
	var bone: Node2D = character.get_bone(zone.bone)
	if bone == null or not vitals.has(zone.id):
		return []
	return PackedVector2Array([bone.to_global(zone.start), bone.to_global(zone.end)])


func get_zone_place(zone: int) -> Vector2:
	var info: BodyZone = BodyZone.all()[zone]
	return character.get_bone(info.bone).to_global((info.start + info.end) * 0.5)


func is_guarding() -> bool:
	var clip: ActionClip = character.get_action()
	return clip != null and clip.kind == ActionClip.Kind.DEFENSE


## Returns true while the fighter was parried or kicked open and can do nothing.
func is_staggered() -> bool:
	return character.recoil.is_stopped() and _broken_off == null


func is_down() -> bool:
	return safe > 0.0


## Returns whether the block that is up covers [param place], in world space.
func covers(place: Vector2) -> bool:
	if not is_guarding():
		return false
	var room: float = rules.weapon_cover
	if get_guard_side() == Blow.On.SHIELD:
		room = rules.shield_cover
	var height: float = (character.global_position.y - place.y) / get_size()
	return absf(height - guard_height) <= room


func get_guard_side() -> Blow.On:
	return Blow.On.SHIELD if vitals.shield > 0.0 else Blow.On.WEAPON


## Returns what the fighter guards with, in world space. Empty for bare hands.
func get_guard_line() -> PackedVector2Array:
	if get_guard_side() == Blow.On.SHIELD:
		return character.get_shield_line()
	if not vitals.has(BodyZone.Id.NEAR_FOREARM):
		return []
	return character.get_weapon_line()


## Returns the place on the body that is nearest to [param point].
func nearest_to(point: Vector2) -> Vector2:
	var best: Vector2 = point
	var gap: float = INF
	for zone: BodyZone in BodyZone.all():
		var line: PackedVector2Array = get_zone_line(zone)
		if line.is_empty():
			continue
		var middle: Vector2 = Geometry2D.get_closest_point_to_segment(point, line[0], line[1])
		var away: float = middle.distance_to(point) - zone.radius * get_size()
		if away <= 0.0:
			return point
		if away < gap:
			gap = away
			best = middle.move_toward(point, zone.radius * get_size())
	return best


## Lets the block follow the mouse up and down.
func _move_guard(delta: float) -> void:
	var motion: MotionInput = character.motion
	var top: float = character.get_leg_length() * 2.0
	var wanted: float = character.get_leg_length() * rules.guard_at
	if motion.has_look_target:
		wanted = (character.global_position.y - motion.look_target.y) / get_size()
		wanted = clampf(wanted, 0.0, top)
	if is_guarding() and _was_guarding:
		guard_height = move_toward(guard_height, wanted, rules.guard_speed * delta)
	else:
		guard_height = wanted
	_was_guarding = is_guarding()
	character.aim_layer.guard_height = guard_height


## Falls over. Nothing hits a fighter who is getting up, so kicks cannot go on forever.
func _fall_down(blow: Blow) -> void:
	var clip: ActionClip = character.definition.find_action(KNOCKDOWN)
	if clip == null:
		_stagger_for(rules.broken_time, rules.hit_pause)
		return
	_broken_off = null
	character.play_action(clip)
	character.recoil.wait = rules.hit_pause
	character.recoil.out_of_control = clip.length / clip.speed
	character.pause_action(rules.hit_pause)
	down = rules.down_time
	safe = clip.length / clip.speed + rules.safe_time
	shove += signf(blow.direction.x) * rules.knockdown_push
	_show_cue(blow.point, FightCues.BREAK, 20.0, "Knocked down")


func _get_up(delta: float) -> void:
	down = maxf(down - delta, 0.0)
	safe = maxf(safe - delta, 0.0)
	var is_safe: bool = safe > 0.0 and down <= 0.0
	character.modulate.a = SAFE_ALPHA if is_safe else 1.0


## Returns true while the weapon is on its way in a blow.
func is_swinging() -> bool:
	var clip: ActionClip = character.get_action()
	if clip == null or not clip.strikes() or clip.strikes_with != ActionClip.Striker.WEAPON:
		return false
	var time: float = character.get_action_time()
	return time >= clip.strike_from and time <= clip.strike_to and not character.recoil.is_stopped()


## Leaves the fighter open after [param clip] bounced off something with [param strength],
## from 0 to 1. The next blow comes later than if it had not.
func lose_control(clip: ActionClip, strength: float) -> void:
	var free_from: float = clip.next_from if clip.next_from > 0.0 else clip.length
	var seconds: float = maxf(free_from - character.get_action_time(), 0.0) / clip.speed
	seconds += lerpf(rules.opening.x, rules.opening.y, strength)
	character.recoil.wait = rules.hit_pause
	character.recoil.out_of_control = seconds
	character.recoil.flight = lerpf(rules.flight.x, rules.flight.y, strength)
	character.pause_action(character.recoil.flight + rules.hit_pause)
	_broken_off = clip


## Staggers after a blow of [param strength], from 0 to 1, was parried.
func be_parried(strength: float) -> void:
	_stagger_for(rules.parried_time, rules.parry_pause)
	character.recoil.flight = lerpf(rules.flight.x, rules.flight.y, strength)
	_pay(rules.parried_cost)


func _stagger_for(seconds: float, pause: float) -> void:
	_broken_off = null
	var clip: ActionClip = character.definition.find_action(STAGGER)
	if clip != null:
		character.play_action(clip)
	else:
		character.stop_action()
	character.recoil.wait = pause
	character.recoil.out_of_control = seconds
	character.pause_action(pause)


## Takes [param cost] from the stamina of whoever moves the body, if that has any.
func _pay(cost: float) -> void:
	var stamina: Stamina = _body.get(&"stamina") as Stamina
	if stamina != null:
		stamina.pay(cost, _body.get(&"stamina_rules") as StaminaRules)


func _step_recoil(delta: float) -> void:
	var recoil: WeaponRecoil = character.recoil
	var clip: ActionClip = character.get_action()
	if recoil.flight > 0.0 and _broken_off != null and clip != _broken_off:
		# Something else, such as staggering, took over.
		recoil.flight = 0.0
	if recoil.step(delta) and clip != null and clip == _broken_off:
		character.stop_action()
	elif clip != null and clip.strikes() and recoil.get_drag() > 0.0:
		character.hold_action_back(delta * clip.speed * recoil.get_drag())


## Chips and sparks where a weapon hits stone.
func show_stone_hit(blow: Blow) -> void:
	_pause_self(rules.hit_pause)
	if _splatter != null:
		_splatter.spark(blow.point, blow.normal * 230.0 + Vector2(0.0, -40.0), 10)


func _pause_self(seconds: float) -> void:
	character.pause_action(seconds)


## Takes a blow that landed.
func take(blow: Blow) -> void:
	if is_dead():
		return
	if _is_guarding_against(blow):
		if blow.on == Blow.On.BODY:
			blow.on = Blow.On.SHIELD if vitals.shield > 0.0 else Blow.On.WEAPON
			blow.point -= blow.direction * 8.0 * get_size()
			blow.normal = -blow.direction
		if blow.kind == AttackBook.Kind.KICK:
			_break_guard(blow)
		elif parry.window > 0.0:
			_parry(blow)
		else:
			_block(blow)
		return
	if blow.on != Blow.On.BODY:
		# Both were striking.
		_block(blow)
		return
	var on_armor: bool = (
		vitals.armor[blow.zone] > 0.0 and character.is_on_armor(blow.zone, blow.point)
	)
	var outcome: Vitals.Outcome = vitals.take(blow, on_armor, rules)
	if on_armor and not outcome.armor_broke:
		if outcome.stopped >= blow.total() * rules.armor_holds:
			blow.bounce = rules.armor_bounce
	_pause(blow, rules.hit_pause * clampf(blow.total() / 20.0, 0.5, 2.0))
	_show_blow(blow, outcome, on_armor)
	if outcome.severed:
		_lose_limb(blow)
	if outcome.died:
		_die(blow.direction * blow.push * 1.5, blow.zone, blow.point)
	elif blow.kind == AttackBook.Kind.KICK and not is_down():
		_fall_down(blow)
	elif is_down():
		shove += blow.direction.x * blow.push * 0.5
	else:
		_push_back(blow)
	was_hit.emit(blow, outcome, false)


## A guard stops what comes from the front to where it is held. A kick finds every guard.
func _is_guarding_against(blow: Blow) -> bool:
	if not is_guarding():
		return false
	var is_covered: bool = blow.on != Blow.On.BODY or covers(blow.point)
	if blow.kind != AttackBook.Kind.KICK and not is_covered:
		return false
	var side: float = blow.attacker.character.global_position.x - character.global_position.x
	return side * character.get_facing() > 0.0


## Throws the weapon back. Whoever swung it finds out from [member Blow.result].
func _parry(blow: Blow) -> void:
	blow.result = Blow.Result.PARRIED
	blow.bounce = rules.parry_bounce
	parry.reset()
	var outcome: Vitals.Outcome = Vitals.Outcome.new()
	outcome.stopped = blow.total()
	_pause(blow, rules.parry_pause)
	if _splatter != null:
		_splatter.spark(blow.point, blow.normal * 340.0 + Vector2(0.0, -90.0), 26)
	_show_cue(blow.point, FightCues.PARRY, 26.0, "Parry")
	was_hit.emit(blow, outcome, true)


## A kick opens the guard, whatever its height.
func _break_guard(blow: Blow) -> void:
	blow.result = Blow.Result.BROKE_GUARD
	parry.reset()
	_push_shield(blow)
	blow.attacker.character.pause_action(rules.hit_pause)
	_stagger_for(rules.broken_time, rules.hit_pause)
	_pay(rules.broken_cost)
	shove += signf(blow.direction.x) * rules.broken_push
	_show_cue(blow.point, FightCues.BREAK, 20.0, "Guard broken")
	was_hit.emit(blow, Vitals.Outcome.new(), true)


func _show_cue(place: Vector2, color: Color, size: float, word: String = "") -> void:
	var cues: FightCues = FightCues.find(self)
	if cues != null:
		cues.show_cue(place, color, size * get_size(), word)


func _block(blow: Blow) -> void:
	blow.result = Blow.Result.BLOCKED
	var on_shield: bool = blow.on == Blow.On.SHIELD
	var outcome: Vitals.Outcome = Vitals.Outcome.new()
	if on_shield:
		outcome = vitals.block(blow, rules)
		character.mark_shield(_armor_mark(blow), blow.point, blow.direction, 5.0)
		_push_shield(blow)
	else:
		outcome.stopped = blow.total()
		_push_weapon(blow)
	if not outcome.armor_broke:
		blow.bounce = rules.shield_bounce if on_shield else rules.weapon_bounce
	if _splatter != null:
		var sparks: int = clampi(roundi(blow.speed * blow.directness() / 110.0), 5, 18)
		_splatter.spark(blow.point, blow.normal * 260.0 + Vector2(0.0, -60.0), sparks)
	if outcome.armor_broke:
		LoosePiece.create(character, character.take_shield(), _fling(blow), randf_range(-9.0, 9.0))
		_disable(character.definition.get_shield_actions(false))
		character.stop_action()
	if is_guarding() or outcome.armor_broke:
		_pay(outcome.stopped * rules.guard_cost)
	_show_cue(blow.point, FightCues.BLOCK, 11.0, "" if not outcome.armor_broke else "Shield broken")
	_pause(blow, rules.hit_pause)
	shove += signf(blow.direction.x) * blow.push * rules.guarded_push
	was_hit.emit(blow, outcome, true)


## The arm behind the shield gives way.
func _push_shield(blow: Blow) -> void:
	var bone: Node2D = character.get_bone(BodyZone.all()[BodyZone.Id.FAR_FOREARM].bone)
	if bone == null:
		return
	var to_rig: Transform2D = character.get_rig_root().global_transform.affine_inverse()
	character.hit_layer.knock(
		bone.name,
		character.get_parents_of(bone.name),
		to_rig.basis_xform(blow.point - bone.global_position),
		to_rig.basis_xform(blow.direction * blow.push * rules.guarded_push)
	)


## The weapon that was hit is knocked aside. If it was striking too, that blow is over.
func _push_weapon(blow: Blow) -> void:
	var line: PackedVector2Array = character.get_weapon_line()
	if line.is_empty():
		return
	var to_rig: Transform2D = character.get_rig_root().global_transform.affine_inverse()
	var push: Vector2 = -blow.normal * blow.speed * blow.directness() * BlowFinder.PASSED_ON
	if is_swinging():
		push *= 2.0
		lose_control(character.get_action(), clampf(blow.speed / rules.reference_speed, 0.0, 1.0))
	character.recoil.jolt(to_rig * line, to_rig * blow.point, to_rig.basis_xform(push))


func _pause(blow: Blow, seconds: float) -> void:
	blow.attacker.character.pause_action(seconds)
	character.pause_action(seconds)


func _push_back(blow: Blow) -> void:
	var bone: Node2D = character.get_bone(BodyZone.all()[blow.zone].bone)
	var to_rig: Transform2D = character.get_rig_root().global_transform.affine_inverse()
	character.hit_layer.knock(
		bone.name,
		character.get_parents_of(bone.name),
		to_rig.basis_xform(blow.point - bone.global_position),
		to_rig.basis_xform(blow.direction * blow.push)
	)
	shove += blow.direction.x * blow.push
	if blow.direction.y < -0.5 and blow.push >= rules.stagger_push:
		_body.velocity.y = blow.direction.y * blow.push
	if blow.push >= rules.stagger_push:
		var clip: ActionClip = character.definition.find_action(STAGGER)
		if clip != null:
			character.play_action(clip)


## Leaves marks, blood and sparks, and takes off armor that broke.
func _show_blow(blow: Blow, outcome: Vitals.Outcome, on_armor: bool) -> void:
	var zone: int = blow.zone
	var share: float = clampf(blow.total() / 24.0, 0.45, 1.6)
	if on_armor:
		character.mark(zone, _armor_mark(blow), blow.point, blow.direction, 5.0 * share + 1.5, true)
		if _splatter != null:
			_splatter.spark(blow.point, -blow.direction * 240.0 + Vector2(0.0, -70.0), 8)
		var left: float = vitals.armor[zone] / maxf(character.armor_strengths[zone], 1.0)
		if left < CRACKS_BELOW and left > 0.0 and _cracked & (1 << zone) == 0:
			_cracked |= 1 << zone
			character.mark(zone, &"cracks", blow.point, blow.direction, 8.0, true)
		if outcome.armor_broke:
			LoosePiece.create(
				character, character.take_plates(zone), _fling(blow), randf_range(-12.0, 12.0)
			)
	var wounds: float = outcome.health_lost / rules.health_shares[zone]
	if wounds < (6.0 if on_armor else 1.0):
		return
	_open_zone = zone
	var kind: StringName = &"bruise"
	if blow.cut > blow.blunt or blow.stab > blow.blunt:
		kind = &"cut" if blow.cut >= blow.stab else &"stab"
		blow.attacker.character.mark_weapon(blow.point)
	var size: float = clampf(2.6 + wounds * 0.15, 3.0, 8.0)
	character.mark(zone, kind, blow.point, blow.direction, size)
	if _splatter == null:
		return
	var drops: int = clampi(roundi(wounds * (0.9 if kind != &"bruise" else 0.25)), 2, 34)
	var speed: Vector2 = blow.direction * (130.0 + blow.push * 0.9) + Vector2(0.0, -70.0)
	_splatter.bleed(blow.point, speed, drops, 0.9)


func _armor_mark(blow: Blow) -> StringName:
	return &"dent" if blow.blunt > maxf(blow.cut, blow.stab) else &"scratch"


## Returns the speed of something knocked off by [param blow].
func _fling(blow: Blow) -> Vector2:
	return blow.direction * (60.0 + blow.push * 0.9) + Vector2(randf_range(-40.0, 40.0), -170.0)


func _lose_limb(blow: Blow) -> void:
	var zone: BodyZone = BodyZone.all()[blow.zone]
	var spin: float = signf(blow.direction.x) * randf_range(5.0, 11.0)
	LoosePiece.create(character, character.take_limb(zone.id), _fling(blow), spin)
	_spurts[zone.id] = SPURT_TIME
	_spurt_time = 0.0
	if _splatter != null:
		_splatter.bleed(blow.point, blow.direction * 330.0 + Vector2(0.0, -120.0), 36, 1.3, 1.6)
	var definition: CharacterDefinition = character.definition
	if BodyZone.WEAPON_ARM.has(zone.id):
		_disable(definition.get_weapon_actions(false))
		_disable([definition.find_action(&"throw")])
	elif BodyZone.SHIELD_ARM.has(zone.id):
		vitals.shield = 0.0
		_disable(definition.get_shield_actions(false))
	if character.get_action() != null and not definition.is_action_enabled(character.get_action()):
		character.stop_action()


func _disable(clips: Array) -> void:
	var off: Array[StringName] = character.definition.disabled_actions.duplicate()
	for clip: ActionClip in clips:
		if clip != null:
			off.append(clip.id)
	character.definition.disabled_actions = off


func _die(push: Vector2, zone: int, point: Vector2) -> void:
	character.stop_action()
	character.recoil.reset()
	parry.reset()
	down = 0.0
	safe = 0.0
	for parts: Array[BodyPart] in [character.take_weapon(), character.take_shield()]:
		LoosePiece.create(
			character, parts, push * 0.4 + Vector2(0.0, -90.0), randf_range(-6.0, 6.0)
		)
	var missing: Array[StringName] = []
	for gone: BodyZone in BodyZone.all():
		if not vitals.has(gone.id):
			missing.append(gone.bone)
	_ragdoll = Ragdoll.create(
		character, missing, get_velocity(), BodyZone.all()[zone].bone, push, point
	)
	character.hit_layer.ragdoll = _ragdoll
	if _ragdoll == null:
		character.play_action_by_id(COLLAPSE)
	shove = 0.0
	died.emit()


func _start_over() -> void:
	if is_instance_valid(_ragdoll):
		_ragdoll.queue_free()
	_ragdoll = null
	_spurts.clear()
	_cracked = 0
	shove = 0.0
	down = 0.0
	safe = 0.0
	vitals = Vitals.new(rules, character.armor_strengths, character.has_shield())
	restored.emit()


## Blood that keeps coming: spurts from stumps and drips from wounds.
func _show_bleeding(delta: float) -> void:
	if _splatter == null:
		return
	_spurt_time += delta
	for zone: int in _spurts.keys():
		_spurts[zone] -= delta
		if _spurts[zone] <= 0.0:
			_spurts.erase(zone)
			continue
		var strength: float = _spurts[zone] / SPURT_TIME
		var beat: float = maxf(sin(_spurt_time * TAU * SPURT_RATE), 0.0)
		if randf() < 0.25 + beat * 0.75:
			_spurt(BodyZone.all()[zone], strength * (0.35 + beat * 0.65))
	if vitals.bleeding > 0.2 and randf() < vitals.bleeding * delta * 5.0:
		_splatter.bleed(get_zone_place(_open_zone), Vector2(0.0, 20.0), 1, 0.5)


func _spurt(zone: BodyZone, strength: float) -> void:
	var bone: Node2D = character.get_bone(zone.bone)
	var holder: Node2D = bone.get_parent() as Node2D
	var out: Vector2 = Vector2.UP
	if zone.id != BodyZone.Id.HEAD:
		var is_lower: bool = zone.parent != BodyZone.Id.TORSO
		out = holder.global_position.direction_to(bone.global_position) if is_lower else Vector2.DOWN
	else:
		out = (holder.to_global(Vector2.UP) - holder.global_position).normalized()
	_splatter.bleed(bone.global_position, out * 260.0 * strength, 2, 0.5, 1.9)
