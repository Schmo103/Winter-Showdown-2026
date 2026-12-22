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
const COLLAPSE: StringName = &"collapse"
## How long a stump spurts, and how often per second.
const SPURT_TIME: float = 2.2
const SPURT_RATE: float = 2.6
## Below this share of its strength, armor shows cracks.
const CRACKS_BELOW: float = 0.5

@export var character: DamageableCharacter
@export var rules: CombatRules

var vitals: Vitals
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
	return not is_dead()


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


## Takes a blow that landed.
func take(blow: Blow) -> void:
	if is_dead():
		return
	if _is_guarding_against(blow):
		_block(blow)
		return
	var on_armor: bool = (
		vitals.armor[blow.zone] > 0.0 and character.is_on_armor(blow.zone, blow.point)
	)
	var outcome: Vitals.Outcome = vitals.take(blow, on_armor, rules)
	_pause(blow, rules.hit_pause * clampf(blow.total() / 20.0, 0.5, 2.0))
	_show_blow(blow, outcome, on_armor)
	if outcome.severed:
		_lose_limb(blow)
	if outcome.died:
		_die(blow.direction * blow.push * 1.5, blow.zone, blow.point)
	else:
		_push_back(blow)
	was_hit.emit(blow, outcome, false)


## A guard stops what comes from the front. It does not reach down to the shins.
func _is_guarding_against(blow: Blow) -> bool:
	var clip: ActionClip = character.get_action()
	if clip == null or clip.kind != ActionClip.Kind.DEFENSE:
		return false
	if blow.zone == BodyZone.Id.NEAR_SHIN or blow.zone == BodyZone.Id.FAR_SHIN:
		return false
	var side: float = blow.attacker.character.global_position.x - character.global_position.x
	return side * character.get_facing() > 0.0


func _block(blow: Blow) -> void:
	var had_shield: bool = vitals.shield > 0.0
	var outcome: Vitals.Outcome = vitals.block(blow)
	var place: Vector2 = blow.point - blow.direction * 8.0 * get_size()
	if had_shield:
		character.mark_shield(_armor_mark(blow), place, blow.direction, 5.0)
	if _splatter != null:
		_splatter.spark(place, -blow.direction * 260.0 + Vector2(0.0, -60.0), 9)
	if outcome.armor_broke:
		LoosePiece.create(character, character.take_shield(), _fling(blow), randf_range(-9.0, 9.0))
		_disable(character.definition.get_shield_actions(false))
		character.stop_action()
	var controller: FighterController = _body as FighterController
	if controller != null and controller.stamina != null:
		controller.stamina.pay(outcome.stopped * rules.guard_cost, controller.stamina_rules)
	_pause(blow, rules.hit_pause)
	shove += signf(blow.direction.x) * blow.push * rules.guarded_push
	was_hit.emit(blow, outcome, true)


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
