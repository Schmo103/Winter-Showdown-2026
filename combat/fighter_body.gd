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
## Emitted for both when their weapons throw each other off.
signal clashed(place: Vector2)
## Emitted when what the fighter strikes with hits a wall or the ground.
signal hit_stone(blow: Blow)


## Where a blow will land, see [method find_landing].
class Landing:
	extends RefCounted
	## Whom it is for, or null.
	var target: FighterBody
	var place: Vector2
	var kind: AttackBook.Kind = AttackBook.Kind.THRUST
	## Whether it gets as far as whoever it is meant for. False with nobody there.
	var is_near: bool = false
	## Whether it is on its way already.
	var is_striking: bool = false


const GROUP: StringName = &"fighter_bodies"
const STAGGER: StringName = &"stagger"
const DASH: StringName = &"dash"
const KNOCKDOWN: StringName = &"knockdown"
## Share of its wind-up after which a kick back is there.
const KICKS_BACK_BY: float = 0.75
## Distance between the middles of two fighters from which they no longer touch, in character pixels.
const CLEAR_OF: float = 26.0
## How fast fighters who overlap get out of each other, in pixels per second, and how far down
## someone's body the feet have to be for that, in character pixels.
const APART_SPEED: float = 130.0
const BODY_HEIGHT: float = 90.0
## Someone this much higher or lower than an opponent does not have to keep the distance of
## [member CombatRules.fighting_gap], in character pixels. That leaves room to jump over them.
const GAP_HEIGHT: float = 45.0
## Heavy attacks stay this far inside the part of the body they are meant for, as a share of it.
const HEAVY_ROOM: float = 0.25
## A blow at someone nearer than this share of what the weapon reaches with a small step starts with a
## step back, and how fast that is, in pixels per second.
const SWINGS_OUT_FROM: float = 0.88
const STANDS: float = 0.1
const MAKES_ROOM: float = 110.0
## How far in front of the middle a foot stamps, in character pixels.
const STAMPS_AHEAD: float = 24.0
const COLLAPSE: StringName = &"collapse"
## How long a stump spurts, and how often per second.
const SPURT_TIME: float = 2.2
const SPURT_RATE: float = 2.6
## Health that hits which can't kill are taken from.
const SPARED: float = 10000.0
## How long a finisher that missed leaves open, compared to a heavy blow. It has swung on for a while already.
const MISSED_FINISHER: float = 0.7
## How far over the head of whom a finisher hits its name is.
const TITLE_ABOVE: float = 10.0
## How big the mark of a hit is.
const WOUND_SIZE: float = 22.0
const FACE_DOWN_RISE: ActionClip = preload("res://combat/finishers/clips/rise_face_down.tres")
const HIT_FLASH: Color = Color(2.6, 1.9, 1.7)
const ARMOR_FLASH: Color = Color(2.0, 2.2, 2.6)
const BLOCK_FLASH: Color = Color(2.6, 2.2, 1.3)
const PARRY_FLASH: Color = Color(1.4, 2.6, 3.0)
## How far in front of its middle a fighter blocks, in character pixels.
const GUARD_FRONT: float = 24.0
## A block starts to go to where a blow will come in this many seconds before it lands, and
## how long after the start of its strike a blow lands.
const SEES_BLOW: float = 0.2
const LANDS_AFTER: float = 0.05
## How far beside the place it is aimed at a blow may come in for the guard that covers that place,
## and how far for an arm that is in the way, in character pixels.
const ZONE_ROOM: float = 12.0
const ARM_ROOM: float = 45.0
## How far the front of a body is from its middle, about, in character pixels.
const BODY_FRONT: float = 14.0
## How far in front of the body it looks for that place, in character pixels.
const MEETS_WITHIN: int = 36
## How far in front of the mouse a swing looks for the front of the body, and how deep it goes in,
## in character pixels.
const FRONT_ROOM: int = 40
const BITE: float = 4.0
## Share of the wind-up during which a blow still adjusts its distance.
const FOLLOWS_UNTIL: float = 0.8
## Place aimed at when there is no mouse, in leg lengths from the feet.
const STRAIGHT_AHEAD: Vector2 = Vector2(1.2, -1.5)
## Height of the shoulder, and how far the arm and the step into a blow reach, in leg lengths.
const SHOULDER_AT: float = -1.45
const ARM_AND_STEP: float = 1.25
## How far the arm alone reaches, and how far a whole step brings it, in leg lengths.
const ARM: float = 0.68
const WHOLE_STEP: float = 0.55
## Share of the step that is always taken, and of the length of the weapon that passes its goal.
const LEAST_STEP: float = 0.35
const PASSES_BY: float = 0.93
## A blow takes the speed of the body along from here on, in pixels per second. It closes in on
## whoever it is meant for by this share of what is missing per second, up to this share of what the
## weapon reaches with a small step.
const CARRIES_FROM: float = 100.0
const CLOSES_IN: float = 8.0
const CHASES_TO: float = 0.8
## Someone who gets away faster than this is running, in pixels per second.
const RUNS_FROM: float = 60.0
## How much faster than their run they get for that, so that armor does not leave them behind.
const CHASES_FASTER: float = 1.25
## How fast it runs out after a miss, in pixels per second each second, and how far ahead there has to
## be floor, in pixels.
const RUNS_OUT: float = 480.0
const FLOOR_AHEAD: float = 16.0
## Whoever faces someone alive this near backs away at a walk, in pixels to the side and up or down.
const FACES_WITHIN: Vector2 = Vector2(330.0, 130.0)
## Most that the step changes in one tick, when the opponent moves during the wind-up.
const STEP_CHANGE: float = 0.08
## Share of its speed a fighter who can do nothing keeps each tick.
const STUNNED_SPEED: float = 0.15
## A surface that faces to the side at least this much is a wall and not a slope.
const STEEP: float = 0.7
## Below this share of its strength, armor shows cracks.
const CRACKS_BELOW: float = 0.5

@export var character: DamageableCharacter
@export var rules: CombatRules
## Fighters of the same team can't hurt each other. Those of team 0 are on their own.
@export var team: int = 0
## Bones have no blood in them. Where they are hit, they chip.
@export var bleeds: bool = true

var vitals: Vitals
var parry: ParryTiming = ParryTiming.new()
## Who parried this fighter, until they can move again.
var parried_by: FighterBody
## Who blocked their blow, as long as they can do nothing because of that.
var blocked_by: FighterBody
## Whom a player faces, whatever they press.
var lock: LockOn = LockOn.new()
## Which blow of a combo comes next.
var combo: Combo = Combo.new(self)
## What the fighter is in the middle of, as the one who does it or the one it is done to, or null.
var finisher: FinisherPlay
## What a block covers.
var stance: GuardStance.Id = GuardStance.Id.MID
## How high the hands of a block are, in character pixels above the ground. It only follows
## [member stance].
var guard_height: float = 0.0
## Seconds until a fighter who was knocked down stands again.
var down: float = 0.0
## Seconds until a kick can stun the fighter again.
var steady: float = 0.0
## Seconds since a kick that the fighter can still kick back at, or INF.
var _since_kick: float = INF
## Whom the drawn blow that is playing steps in to.
var _steps_to: FighterBody
var _kicked_by: FighterBody
## Speed the blows gave the body, on top of how it moves itself.
var shove: float = 0.0

## Who gave it that speed with a blow.
var _pusher: FighterBody
var _body: CharacterBody2D
## The physics layer that the others run into. A dead fighter is on none.
var _layer: int = 0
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
## Where the mouse was when the blow began, whom it is meant for, and where they stood then.
var _clicked: Vector2 = Vector2.ZERO
var _target: FighterBody
## Whether the blow snaps to a part of the body, and to which. A kick always goes for the middle.
var _snaps: bool = false
var _zone: GuardStance.Id = GuardStance.Id.MID
var _clicked_from: float = 0.0
## Whom a blow that was started in a run chases, how fast, and how near it wants to get.
var _chased: FighterBody
var _chase_speed: float = 0.0
var _chase_gap: float = 0.0
## Where the body was a tick ago.
var _last_x: float = 0.0
## How fast the fighter came at someone who was too near to go on.
var _held_back: float = 0.0
## Whether the fighter keeps the room they made for their blow.
var _holds_room: bool = false
## Fighters this one rolled into and is not clear of yet.
var _passing: Array[CharacterBody2D] = []
## The fall as it is played, for each one that is drawn.
var _falls: Dictionary[ActionClip, ActionClip] = {}
## The same for getting up without the fall.
var _rises: Dictionary[ActionClip, ActionClip] = {}


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(Gore.GROUP)
	_body = get_parent() as CharacterBody2D
	_layer = _body.collision_layer
	character.rebuilt.connect(_start_over)
	character.action_started.connect(_on_action_started)
	if character.get_rig_root() != null:
		_start_over()


func _physics_process(delta: float) -> void:
	if vitals == null:
		return
	if _splatter == null:
		_splatter = Splatter.find(self)
	if finisher != null:
		_show_bleeding(delta)
		return
	parry.step(delta)
	combo.step(delta)
	if parried_by != null and not is_staggered():
		parried_by = null
	_move_guard(delta)
	_keep_range()
	_chase(delta)
	_make_room(delta)
	_step_into_kick(delta)
	_stamp(delta)
	_go_to_meet(delta)
	_get_up(delta)
	_pass_through()
	if blocked_by != null:
		_see_heavy()
	_step_recoil(delta)
	# Nobody bleeds to death halfway through a finisher.
	if finisher == null and vitals.step(delta, rules):
		_die(Vector2.ZERO, BodyZone.Id.TORSO, get_zone_place(BodyZone.Id.TORSO))
	character.open_for = maxf(character.open_for - delta, 0.0)
	character.unguarded_for = maxf(character.unguarded_for - delta, 0.0)
	var is_stunned: bool = is_staggered() or is_down() and not character.can_act()
	if is_stunned and _body.is_on_floor():
		_body.velocity.x *= STUNNED_SPEED
	if shove != 0.0:
		var stop: KinematicCollision2D = _body.move_and_collide(Vector2(shove * delta, 0.0))
		if stop != null and stop.get_normal().x * shove < 0.0 and is_instance_valid(_pusher):
			# With the back to a wall there is no way to go, so the other one has to.
			if absf(stop.get_normal().x) > STEEP:
				_pusher.shove = -shove
				shove = 0.0
		shove = move_toward(shove, 0.0, rules.push_friction * delta)
	else:
		_pusher = null
	_keep_gap(delta)
	_body.set(&"burden", get_burden())
	_step_lock()
	_body.set(&"faces_opponent", _is_facing_anyone())
	_show_bleeding(delta)


## Only players lock on. The computer turns by itself.
func _step_lock() -> void:
	var fighter: FighterController = _body as FighterController
	if fighter == null or not fighter.faces_pointer:
		return
	if fighter.climbing != null and fighter.climbing.is_climbing():
		lock.reset()
	else:
		var way: float = fighter.pad.aim.x - character.global_position.x
		var side: float = signf(way) if absf(way) > PlatformerController2D.POINTER_MARGIN else 0.0
		lock.step(self, fighter.pad.is_just_pressed(ControlLayout.LOCK), side)
	fighter.faced = lock.target.character if lock.target != null else null


## Returns the health of the unhurt fighter. Bigger ones have more.
func get_most_health() -> float:
	return rules.health_for(character.body_size)


## Returns the share of its speed that the fighter loses to its size and to the armor it still wears.
## Below 0 for a small one without armor, who is faster than others.
func get_burden() -> float:
	var weight: float = 0.0
	for zone: int in BodyZone.COUNT:
		if vitals.armor[zone] > 0.0 and vitals.has(zone):
			weight += character.armor_weights[zone]
	return rules.burden_for(character.body_size, weight)


## Makes the fighter whole again.
func restore() -> void:
	character.restore()


## Returns whether the blows of this fighter are meant for [param other].
func is_against(other: FighterBody) -> bool:
	return other != self and (team == 0 or team != other.team)


func is_dead() -> bool:
	return vitals == null or vitals.is_dead()


## Nothing hits a fighter who rolls, or who is in the middle of a finisher that has its victim already.
func can_be_hit() -> bool:
	var is_busy: bool = finisher != null and finisher.has_them()
	return not is_dead() and not is_rolling() and not is_busy


## Ends the fight for this fighter without a blow, as a fall off the level does.
func kill() -> void:
	if is_dead():
		return
	vitals.health = 0.0
	_die(Vector2.ZERO, BodyZone.Id.TORSO, get_zone_place(BodyZone.Id.TORSO))


## Returns true from the start of a roll until the fighter is back on their feet.
func is_rolling() -> bool:
	var clip: ActionClip = character.get_action()
	return (
		clip != null
		and clip.id == FighterController.ROLL_CLIP
		and character.get_action_time() < clip.lead_out()
	)


func is_dashing() -> bool:
	var clip: ActionClip = character.get_action()
	return clip != null and clip.id == DASH and character.get_action_time() < clip.lead_out()


## Returns whether the fighter gets through others now, in a roll or a dash.
func passes_others() -> bool:
	return is_dashing() or is_rolling()


## Returns whether the fighter runs or dashes the way they face.
func is_running() -> bool:
	if is_dashing():
		return true
	var controller: FighterController = _body as FighterController
	if controller == null or character.get_action() != null or not controller.is_on_floor():
		return false
	return controller.is_running_forward()


## Returns whether the fighter has lost much of their health.
func is_hurt() -> bool:
	return vitals.health <= get_most_health() * rules.hurt_below


## Returns whether the fighter is winding up or swinging a blow that has not come to its end.
func is_about_to_hit() -> bool:
	var clip: ActionClip = character.get_action()
	return clip != null and clip.strikes() and character.get_action_time() < clip.strike_to and not is_open()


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
	return character.get_zone_line(zone.id) if vitals.has(zone.id) else PackedVector2Array()


## Returns the middle of [param zone] in world space, or that of the torso if it is not there.
func get_zone_place(zone: int) -> Vector2:
	var line: PackedVector2Array = character.get_zone_line(zone)
	if line.is_empty():
		line = character.get_zone_line(BodyZone.Id.TORSO)
	return (line[0] + line[1]) * 0.5


## Returns the part of the body that is seen at [param point], at most [param room] beside it, or
## null.
func find_zone_at(point: Vector2, room: float, with_arms: bool = true) -> BodyZone:
	var front: BodyZone = null
	for zone: BodyZone in BodyZone.all():
		if not with_arms and (zone.id in BodyZone.WEAPON_ARM or zone.id in BodyZone.SHIELD_ARM):
			continue
		var line: PackedVector2Array = get_zone_line(zone)
		if line.is_empty() or front != null and zone.depth >= front.depth:
			continue
		var middle: Vector2 = Geometry2D.get_closest_point_to_segment(point, line[0], line[1])
		if middle.distance_to(point) <= (zone.radius + room) * get_size():
			front = zone
	return front


func is_guarding() -> bool:
	var clip: ActionClip = character.get_action()
	return clip != null and clip.kind == ActionClip.Kind.DEFENSE


## Returns true while the fighter was parried or kicked open and can do nothing.
func is_staggered() -> bool:
	return character.recoil.is_stopped() and _broken_off == null


func is_down() -> bool:
	return down > 0.0


## Returns whether the head is far below where it is when standing.
func is_ducked() -> bool:
	if is_down() or not vitals.has(BodyZone.Id.HEAD):
		return false
	return height_of(get_zone_place(BodyZone.Id.HEAD)) < rules.ducked_below


## A high thrust goes over whoever ducks, however wide the weapon swings.
func passes_over(other: FighterBody) -> bool:
	return _snaps and _zone == GuardStance.Id.HIGH and is_striking() and other.is_ducked()


## Returns whether the block that is up covers [param zone], hit at [param place] in world space.
## Where the torso meets the legs or the head, the guard for the height of the blow will do too.
## A heavy attack of [param kind] is only stopped by its own guard, wherever it lands.
func covers(zone: int, place: Vector2, kind: int = -1) -> bool:
	if not is_guarding():
		return false
	if AttackBook.is_heavy(kind):
		return stance == GuardStance.against(kind)
	var height: float = height_of(place)
	return GuardStance.covering(zone, height, rules) == stance or (
		GuardStance.at(height, -1, rules) == stance
	)


## Returns the stance that would stop a blow at [param zone], hit at [param place] in world space.
func get_stance_for(zone: int, place: Vector2, kind: int = -1) -> GuardStance.Id:
	if AttackBook.is_heavy(kind):
		return GuardStance.against(kind)
	return GuardStance.covering(zone, height_of(place), rules)


## Returns how high [param place] is above the feet, in leg lengths.
func height_of(place: Vector2) -> float:
	return (character.global_position.y - place.y) / (character.get_leg_length() * get_size())


func get_guard_side() -> Blow.On:
	return Blow.On.SHIELD if vitals.shield > 0.0 else Blow.On.WEAPON


## Returns the line in front of the body that shows what [param of] covers, in world space, from the
## top down.
func get_cover_line(of: GuardStance.Id) -> PackedVector2Array:
	var span: Vector2 = GuardStance.span_of(of, rules) * character.get_leg_length()
	var front: float = GUARD_FRONT * character.get_facing()
	return PackedVector2Array(
		[
			character.global_position + Vector2(front, -span.y) * get_size(),
			character.global_position + Vector2(front, -span.x) * get_size(),
		]
	)


func is_facing(other: FighterBody) -> bool:
	var side: float = other.character.global_position.x - character.global_position.x
	return side * character.get_facing() > 0.0


## Returns whether a blow from here would get to [param place], in world space.
func can_reach(place: Vector2) -> bool:
	return get_shoulder().distance_to(place) <= get_reach() + 0.5


## Returns where the arm of a standing fighter begins, in world space.
func get_shoulder() -> Vector2:
	var unit: float = character.get_leg_length() * get_size()
	return character.global_position + Vector2(0.0, SHOULDER_AT * unit)


## Returns how far from the shoulder the weapon gets.
func get_reach() -> float:
	return (character.aim_layer.length + ARM_AND_STEP * character.get_leg_length()) * get_size()


## Returns how far from the shoulder the weapon gets with no more than a small step.
func get_easy_reach() -> float:
	var arm: float = (ARM + LEAST_STEP * WHOLE_STEP) * character.get_leg_length()
	return (character.aim_layer.length * PASSES_BY + arm) * get_size()


## Returns how far away, from middle to middle, a light blow on the ground still hits someone who stands. 0
## without drawn ones, see [member DrawnBlow.reach].
func get_strike_reach() -> float:
	var known: AttackSet = rules.attacks.find_set(character.definition)
	if known == null or known.lights.is_empty() or not vitals.has(BodyZone.Id.NEAR_FOREARM):
		return 0.0
	return known.lights[GuardStance.Id.MID].reach * get_size()


## Returns where the blow lands that is on its way, or that would come next: the one that a combo goes on
## with, or a light one.
func find_landing() -> Landing:
	var landing: Landing = Landing.new()
	var clip: ActionClip = character.get_action()
	var time: float = character.get_action_time()
	landing.is_striking = clip != null and clip.strikes() and time <= clip.strike_to
	var next: int = combo.get_next()
	if landing.is_striking:
		landing.kind = rules.attacks.kind_of(clip)
	elif next >= 0:
		landing.kind = next as AttackBook.Kind
	var mouse: Vector2 = _find_aim()
	var target: FighterBody = AutoRange.find_target(self, mouse)
	if target == null:
		target = AutoRange.find_target(self, Vector2(mouse.x, get_shoulder().y))
	landing.target = target
	var drawn: DrawnBlow = rules.attacks.find_drawn(clip) if landing.is_striking else null
	if not landing.is_striking and _body.is_on_floor():
		drawn = pick_drawn(landing.kind)
	if drawn != null:
		_find_drawn_landing(landing, drawn, target, clip, time)
		return landing
	if landing.is_striking:
		landing.place = get_aim()
		landing.is_near = true
		return landing
	var zone: GuardStance.Id = AutoRange.pick_zone(self, target, mouse)
	landing.place = AutoRange.snap(self, target, mouse, zone)
	if target != null:
		landing.place = AutoRange.place_on(
			target, landing.place, character.global_position.x, false
		)
		landing.is_near = can_reach(landing.place)
	return landing


## A drawn blow always lands at the same height, on the front of whoever is there.
func _find_drawn_landing(
	landing: Landing, drawn: DrawnBlow, target: FighterBody, clip: ActionClip, time: float
) -> void:
	var here: Vector2 = character.global_position
	var unit: float = character.get_leg_length() * get_size()
	var height: float = here.y - drawn.hits_at * unit
	var reach: float = drawn.reach * get_size()
	# The steps it has already taken, or those that are left of the blow before it.
	if landing.is_striking:
		reach -= DrawnBlow.travel(clip, 0.0, time) * unit / 100.0
	elif clip != null and combo.get_next() >= 0:
		reach += maxf(DrawnBlow.travel(clip, time, combo.get_leave_time()), 0.0) * unit / 100.0
	if target == null:
		var side: float = character.get_facing()
		landing.place = Vector2(here.x + side * (reach - BODY_FRONT * get_size()), height)
		return
	var there: Vector2 = target.character.global_position
	if landing.kind == AttackBook.Kind.OVERHEAD and not drawn.stabs:
		# It comes down on top of the head, however tall they are.
		height = minf(height, AutoRange.span_of(target).x)
	# A flat swing comes around past the viewer and meets them in the middle, and a stab at the legs goes in
	# between them.
	var light: int = rules.attacks.find_set(character.definition).find_light(drawn)
	var goes_in: bool = light == (GuardStance.Id.LOW if drawn.stabs else GuardStance.Id.MID)
	landing.place = AutoRange.place_on(target, Vector2(there.x, height), here.x, not goes_in)
	landing.is_near = absf(there.x - here.x) <= reach


## Returns how much of a step a blow at [param goal] takes, from 0 to 1.
func _find_step(goal: Vector2) -> float:
	var arm: float = ARM * character.get_leg_length()
	var near: float = (character.aim_layer.length * PASSES_BY + arm) * get_size()
	var whole: float = WHOLE_STEP * character.get_leg_length() * get_size()
	return clampf((get_shoulder().distance_to(goal) - near) / whole, LEAST_STEP, 1.0)


func is_striking() -> bool:
	var clip: ActionClip = character.get_action()
	return clip != null and clip.strikes()


## Returns where the blow that is playing goes, in world space.
func get_aim() -> Vector2:
	if character.aim_layer.aim_at != Vector2.INF:
		return character.aim_layer.aim_at
	return _find_aim()


## Returns the drawn blow that the button for [param kind] is for now, or null. The mouse picks the light one.
func pick_drawn(kind: AttackBook.Kind) -> DrawnBlow:
	var mouse: Vector2 = _find_aim()
	var zone: GuardStance.Id = AutoRange.pick_zone(self, AutoRange.find_target(self, mouse), mouse)
	return rules.attacks.pick_drawn(character.definition, kind, zone)


## Call this when the button for [param kind] is pressed. Returns the blow that it strikes: the next one of
## a combo, or the usual one of the weapon. Null if the arm for it is gone.
func pick_blow(kind: AttackBook.Kind) -> ActionClip:
	var next: ActionClip = combo.press(kind)
	if next != null:
		return next
	var drawn: DrawnBlow = pick_drawn(kind) if _body.is_on_floor() else null
	if drawn != null:
		return drawn.clip
	return rules.attacks.find_attack(character.definition, kind)


## A blow goes where the mouse was when it started.
func _on_action_started(clip: ActionClip) -> void:
	if finisher != null:
		return
	if rules.attacks.follows(clip):
		# It follows right away, although the fighter could do nothing else yet.
		character.open_for = 0.0
		character.unguarded_for = 0.0
	var signature: Finisher = rules.attacks.find_finisher(clip)
	if signature != null:
		_start_finisher(signature, clip)
		return
	if not clip.strikes():
		combo.start(clip, false)
		character.aim_layer.aim_at = Vector2.INF
		return
	var kind: AttackBook.Kind = rules.attacks.kind_of(clip)
	var is_heavy: bool = AttackBook.is_heavy(kind)
	_clicked = _find_aim()
	_snaps = false
	_steps_to = null
	if is_heavy:
		_clicked.y = _find_heavy_height(kind)
	elif rules.auto_range:
		var aimed_at: FighterBody = AutoRange.find_target(self, _clicked)
		_snaps = true
		_zone = GuardStance.Id.MID
		if kind != AttackBook.Kind.KICK:
			_zone = AutoRange.pick_zone(self, aimed_at, _clicked)
			_zone = rules.attacks.zone_of(character.definition, clip, _zone)
		_clicked = AutoRange.snap(self, aimed_at, _clicked, _zone)
	if rules.auto_range:
		_target = AutoRange.find_target(self, _clicked)
		if _target != null:
			_clicked_from = _target.character.global_position.x
		var on_front: bool = is_heavy or rules.attacks.is_swipe(character.definition, clip)
		character.aim_layer.aim_at = AutoRange.find(self, _clicked, on_front, false, _snaps)
	else:
		_target = null
		character.aim_layer.aim_at = _find_front(_clicked) if is_heavy else _clicked
	if _target != null:
		lock.strike_at(self, _target)
	combo.start(clip, _target != null)
	character.aim_layer.step = _find_step(character.aim_layer.aim_at)
	character.aim_layer.is_free = _is_way_free(clip)
	_start_chase()


## Returns whether the fighter has all that [param signature] takes, and whoever it is for too.
func can_finish(signature: Finisher) -> bool:
	for arm: int in [BodyZone.Id.NEAR_FOREARM, BodyZone.Id.FAR_FOREARM]:
		if not vitals.has(arm):
			return false
	var target: FighterBody = _find_victim(signature)
	return character.has_human_body() and (target == null or target.character.has_human_body())


func _find_victim(signature: Finisher) -> FighterBody:
	var unit: float = character.get_leg_length() * get_size() / signature.drawn_leg
	return AutoRange.find_target(self, _find_aim(), signature.reach * unit)


## Returns whether there is someone near enough for [param signature].
func has_victim(signature: Finisher) -> bool:
	return _find_victim(signature) != null


func _start_finisher(signature: Finisher, clip: ActionClip) -> void:
	_target = _find_victim(signature)
	if _target != null:
		lock.strike_at(self, _target)
	combo.start(clip, _target != null)
	combo.stop()
	_steps_to = null
	character.aim_layer.aim_at = Vector2.INF
	var play: FinisherPlay = FinisherPlay.start(signature, clip, self, _target, combo.get_finisher_share())
	if _target != null and _target.blocked_by == self and combo.is_counter():
		# Whoever answers a block in time gets them.
		var recoil: WeaponRecoil = _target.character.recoil
		recoil.out_of_control = maxf(recoil.out_of_control, play.get_time_left() + 0.05)


## Leaves the fighter to [param play], or to themselves again if that is null.
func be_led(play: FinisherPlay) -> void:
	finisher = play
	var is_led: bool = play != null
	character.is_led = is_led
	(_body as FighterController).is_led = is_led
	combo.stop()
	parry.reset()
	character.recoil.reset()
	character.open_for = 0.0
	character.unguarded_for = 0.0
	_broken_off = null
	parried_by = null
	shove = 0.0
	down = 0.0
	end_chase()
	character.aim_layer.aim_at = Vector2.INF
	_last_x = _body.global_position.x
	# A finisher also ends when the whole fight is left.
	if is_inside_tree():
		_pass_overlapping()


## Lets this fighter and [param other] through each other until they are apart again.
func pass_through(other: FighterBody) -> void:
	if not other._body in _passing:
		_passing.append(other._body)
		_ignore(other._body, true)


## Takes one of the hits of a finisher. [param title] is what it says over the head, if it is the last one.
## Without [param can_die] some health stays. Returns whether it was too much for them, dead or not.
func suffer(blow: Blow, title: String, can_die: bool) -> bool:
	if is_dead():
		return true
	var is_last: bool = not title.is_empty()
	blow.defender = self
	var on_armor: bool = (
		vitals.armor[blow.zone] > 0.0 and character.is_on_armor(blow.zone, blow.point)
	)
	var spared: float = 0.0 if can_die else SPARED
	vitals.health += spared
	var outcome: Vitals.Outcome = vitals.take(blow, on_armor, rules)
	vitals.health -= spared
	var is_end: bool = vitals.health <= 0.0
	if not can_die:
		vitals.health = maxf(vitals.health, 1.0)
	_show_blow(blow, outcome, on_armor)
	character.flash(blow.zone, ARMOR_FLASH if on_armor and outcome.stopped > outcome.health_lost else HIT_FLASH)
	var cues: FightCues = FightCues.find(self)
	if cues != null:
		var tall: float = (rules.top_at * character.get_leg_length() + TITLE_ABOVE) * get_size()
		cues.show_cue(
			blow.point,
			FightCues.HIT,
			WOUND_SIZE * get_size(),
			title,
			FightCues.Shape.FINISH if is_last else FightCues.Shape.BURST,
			blow.direction,
			maxf(blow.point.y - character.global_position.y + tall, FightCues.WORD_LIFT)
		)
	if outcome.severed:
		_lose_limb(blow)
	if outcome.died:
		_die(blow.direction * blow.push * 1.5, blow.zone, blow.point)
	was_hit.emit(blow, outcome, false)
	return is_end


## Dies of [param blow] of a finisher, which held them until now, and goes limp.
func perish(blow: Blow) -> void:
	if is_dead():
		return
	vitals.health = 0.0
	_die(Vector2.ZERO, blow.zone, get_zone_place(blow.zone))


## Gets up after a finisher, from the face or from the back.
func rise(is_face_down: bool) -> void:
	var clip: ActionClip = FACE_DOWN_RISE if is_face_down else _find_rise()
	if clip == null or is_dead():
		return
	character.play_action(clip, character.get_facing())
	character.recoil.out_of_control = clip.next_from
	down = clip.length


## Returns the end of the fall, from where the fighter lies on the ground.
func _find_rise() -> ActionClip:
	var fall: ActionClip = _find_fall()
	if fall == null:
		return null
	if not _rises.has(fall):
		var first: int = 1
		for index: int in range(1, fall.keys.size()):
			if absf(fall.keys[index].spin) >= absf(fall.keys[first].spin):
				first = index
		var clip: ActionClip = fall.duplicate() as ActionClip
		var starts: float = fall.keys[first].time
		var keys: Array[ActionKey] = []
		for key: ActionKey in fall.keys.slice(first):
			var other: ActionKey = key.duplicate() as ActionKey
			other.time -= starts
			other.travel -= fall.keys[first].travel
			keys.append(other)
		clip.keys = keys
		clip.length -= starts
		clip.next_from -= starts
		_rises[fall] = clip
	return _rises[fall]


## Leaves the fighter open after a finisher that got nobody. [param zone] is where it should have landed.
func miss_with(zone: int) -> void:
	var ahead: float = character.get_facing() * character.get_leg_length() * get_size()
	_show_cue(get_zone_place(zone) + Vector2(ahead, 0.0), FightCues.MISS, 5.0, "Miss")
	character.stop_action()
	character.open_for = rules.missed_time.y * MISSED_FINISHER
	character.unguarded_for = character.open_for


## An overhead goes for the upper body and an underhand for the legs. The mouse only chooses within
## that. Returns how high that is in world space.
func _find_heavy_height(kind: AttackBook.Kind) -> float:
	var target: FighterBody = null
	if rules.auto_range:
		target = AutoRange.find_target(self, _clicked)
		if target == null:
			target = AutoRange.find_target(self, Vector2(_clicked.x, get_shoulder().y))
	var who: FighterBody = target if target != null else self
	var unit: float = who.character.get_leg_length() * who.get_size()
	var feet: float = who.character.global_position.y
	var span: Vector2 = GuardStance.span_of(GuardStance.against(kind), rules)
	var room: float = (span.y - span.x) * HEAVY_ROOM
	return clampf(_clicked.y, feet - (span.y - room) * unit, feet - (span.x + room) * unit)


## Returns whether [param clip] can swing wide: at nobody, at the first thing in its way, or flat.
func _is_way_free(clip: ActionClip) -> bool:
	if _target == null or rules.attacks.is_swipe(character.definition, clip):
		return true
	var zone: BodyZone = _target.find_zone_at(character.aim_layer.aim_at, 2.0, false)
	if zone == null:
		return true
	if rules.attacks.kind_of(clip) == AttackBook.Kind.OVERHEAD:
		return zone.id == BodyZone.Id.HEAD
	return zone.id in BodyZone.LEGS


## During the wind-up the distance follows whoever the blow is meant for. The height stays.
func _keep_range() -> void:
	var clip: ActionClip = character.get_action()
	if _target == null or clip == null or not clip.strikes() or _target.is_dead():
		_target = null
		return
	var until: float = clip.strike_to if _chase_speed != 0.0 else clip.strike_from * FOLLOWS_UNTIL
	if character.get_action_time() > until:
		_target = null
		return
	var moved: float = _target.character.global_position.x - _clicked_from
	var mouse: Vector2 = _clicked + Vector2(moved, 0.0)
	if AutoRange.find_target(self, mouse) == _target:
		if _snaps:
			mouse = AutoRange.snap(self, _target, mouse, _zone)
		var on_front: bool = (
			AttackBook.is_heavy(rules.attacks.kind_of(clip))
			or rules.attacks.is_swipe(character.definition, clip)
		)
		var goal: Vector2 = AutoRange.find(self, mouse, on_front, _follows_a_runner(), _snaps)
		character.aim_layer.move_aim(goal)
		var way: float = _find_step(goal) - character.aim_layer.step
		character.aim_layer.step += clampf(way, -STEP_CHANGE, STEP_CHANGE)


## A blow at someone takes the speed along with which the fighter comes at them, so that nobody gets
## out of its way just by running.
func _start_chase() -> void:
	end_chase()
	if _target == null or not _body.is_on_floor():
		return
	var gap: float = _target.character.global_position.x - character.global_position.x
	var speed: float = _body.velocity.x
	var movement: PlatformerMovement = _body.get(&"movement") as PlatformerMovement
	if _held_back != 0.0 and movement != null:
		# They press on and only stand because the other one is in the way.
		speed = signf(_held_back) * movement.run_speed * (1.0 - get_burden())
	if absf(speed) < CARRIES_FROM or speed * gap <= 0.0:
		return
	_chased = _target
	_chase_speed = speed
	_chase_gap = get_easy_reach() * CHASES_TO
	_body.set(&"carried", _chase_speed)


## Stops where it is, as when the blow has landed.
func end_chase() -> void:
	_chased = null
	_chase_speed = 0.0
	_body.set(&"carried", 0.0)


## Keeps up with whoever is chased until the blow is over. One that missed slides on for a bit.
func _chase(delta: float) -> void:
	if _chase_speed == 0.0:
		return
	var clip: ActionClip = character.get_action()
	var is_over: bool = clip == null or not clip.strikes() or character.recoil.is_stopped()
	if is_over or not _body.is_on_floor() or _body.is_on_wall():
		end_chase()
		return
	var side: float = signf(_chase_speed)
	if character.get_action_time() > clip.strike_to:
		_chase_speed = move_toward(_chase_speed, 0.0, RUNS_OUT * delta)
	var speed: float = absf(_chase_speed)
	var gap: float = 0.0
	if is_instance_valid(_chased) and not _chased.is_dead():
		gap = (_chased.character.global_position.x - character.global_position.x) * side
	# Someone who got past is not in the way any more.
	if gap > 0.0:
		var theirs: float = _chased.get_velocity().x * side
		speed = clampf(theirs + (gap - _chase_gap) * CLOSES_IN, 0.0, speed * CHASES_FASTER)
	if not _has_floor_ahead(side):
		speed = 0.0
	_body.set(&"carried", speed * side)
	if _chase_speed == 0.0:
		end_chase()


## Returns whether this fighter chases someone who is running away right now.
func _follows_a_runner() -> bool:
	if _chase_speed == 0.0 or not is_instance_valid(_chased):
		return false
	return _chased.get_velocity().x * signf(_chase_speed) > RUNS_FROM


## Steps back in the wind-up from someone too near for the weapon, so that the arm can swing all the way
## out. It holds that place until the blow is over, even if the fighter presses on.
func _make_room(delta: float) -> void:
	if _holds_room and _chase_speed == 0.0:
		_body.set(&"carried", 0.0)
	var held: bool = _holds_room
	_holds_room = false
	var clip: ActionClip = character.get_action()
	if clip == null or not clip.strikes() or _follows_a_runner() or not _body.is_on_floor():
		return
	var drawn: DrawnBlow = rules.attacks.find_drawn(clip)
	if drawn != null:
		_step_to_reach(drawn, delta)
		return
	if clip.strikes_with != ActionClip.Striker.WEAPON or clip.moves_shield:
		return
	var time: float = character.get_action_time()
	if time > clip.strike_to or character.recoil.is_stopped():
		return
	var speed: float = STANDS
	var side: float = -character.get_facing()
	if _target != null and time <= clip.strike_from:
		var way: Vector2 = character.aim_layer.aim_at - get_shoulder()
		var reach: float = get_easy_reach() * SWINGS_OUT_FROM
		var missing: float = sqrt(maxf(reach * reach - way.y * way.y, 0.0)) - absf(way.x)
		side = -signf(way.x)
		if missing > 0.0:
			held = true
			if _has_floor_ahead(side):
				speed = clampf(missing * CLOSES_IN, STANDS, MAKES_ROOM)
	if held:
		_holds_room = true
		_body.set(&"carried", side * speed)


## Whoever strikes [param drawn] steps in only until its blade and not its handle is on the opponent, and
## a little back if they stand too near for that.
func _step_to_reach(drawn: DrawnBlow, delta: float) -> void:
	var room: float = INF
	if _target != null:
		_steps_to = _target
	# They stay in the way for as long as the blow lasts.
	if is_instance_valid(_steps_to) and not _steps_to.is_dead() and is_facing(_steps_to):
		room = absf(_steps_to.character.global_position.x - character.global_position.x)
		room -= drawn.meets_at * get_size()
		if room < 0.0:
			room *= CLOSES_IN * delta
	character.aim_layer.room_ahead = room


## A kick takes a step forward, which gives it more range.
func _step_into_kick(delta: float) -> void:
	var clip: ActionClip = character.get_action()
	if clip == null or not clip.strikes() or not _body.is_on_floor() or _follows_a_runner():
		return
	if rules.attacks.kind_of(clip) != AttackBook.Kind.KICK or character.recoil.wait > 0.0:
		return
	var side: float = character.get_facing()
	if character.get_action_time() < clip.strike_from and _has_floor_ahead(side):
		var step: float = rules.kick_step * get_size() * delta / clip.strike_from
		if is_instance_valid(_kicked_by) and clip == rules.attacks.find_kick_back(character.definition):
			# It goes all the way to who kicked first, who has got away by then.
			var gap: float = absf(_kicked_by.character.global_position.x - character.global_position.x)
			var left: float = maxf(clip.strike_from * KICKS_BACK_BY - character.get_action_time(), delta)
			var most: float = rules.kick_back_step * get_size() * delta / clip.strike_from
			step = clampf((gap - rules.fighting_gap * get_size()) * delta / left, 0.0, most)
		_body.move_and_collide(Vector2(side * step, 0.0))


## Throws up snow where a foot comes down hard.
func _stamp(delta: float) -> void:
	var clip: ActionClip = character.get_action()
	var drawn: DrawnBlow = rules.attacks.find_drawn(clip)
	if drawn == null or drawn.snow == 0 or _splatter == null or not _body.is_on_floor():
		return
	var time: float = character.get_action_time()
	var stamps_at: float = drawn.stamps_at + clip.strike_from - drawn.clip.strike_from
	if time >= stamps_at and time - delta < stamps_at:
		var place: Vector2 = character.global_position
		place += Vector2(character.get_facing() * STAMPS_AHEAD * get_size(), -1.0)
		for side: float in [-1.0, 1.0]:
			_splatter.puff(place, Vector2(side * 95.0, -75.0), drawn.snow)


func _has_floor_ahead(side: float) -> bool:
	var from: Vector2 = _body.global_position + Vector2(side * FLOOR_AHEAD, -FLOOR_AHEAD)
	var query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
		from, from + Vector2(0.0, FLOOR_AHEAD * 3.0), _body.collision_mask, [_body.get_rid()]
	)
	return not _body.get_world_2d().direct_space_state.intersect_ray(query).is_empty()


## Returns whether someone to fight is near on the side this fighter faces.
func _is_facing_anyone() -> bool:
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var other: FighterBody = node as FighterBody
		if not is_against(other) or other.is_dead() or not is_facing(other):
			continue
		var gap: Vector2 = other.character.global_position - character.global_position
		if absf(gap.x) < FACES_WITHIN.x and absf(gap.y) < FACES_WITHIN.y:
			return true
	return false


## Returns where a swing at [param goal] meets whoever stands there, at the same height. A swing that
## went for their middle would run into what is above or below it.
func _find_front(goal: Vector2) -> Vector2:
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var other: FighterBody = node as FighterBody
		if not is_against(other) or other.is_dead() or other.find_zone_at(goal, 2.0) == null:
			continue
		var way: Vector2 = Vector2(signf(goal.x - character.global_position.x), 0.0)
		for step: int in range(FRONT_ROOM, 0, -1):
			var place: Vector2 = goal - way * step * get_size()
			var zone: BodyZone = other.find_zone_at(place, 0.0, false)
			if zone != null:
				return place + way * minf(BITE, step) * get_size()
	return goal


## Returns where the mouse is, in world space.
func _find_aim() -> Vector2:
	if character.motion.has_look_target:
		return character.motion.look_target
	var unit: float = character.get_leg_length() * get_size()
	return character.global_position + STRAIGHT_AHEAD * Vector2(character.get_facing(), 1.0) * unit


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


## Lets the mouse choose the stance. Bringing a block to another one can parry, as raising it can.
func _move_guard(delta: float) -> void:
	var motion: MotionInput = character.motion
	var unit: float = character.get_leg_length()
	var height: float = rules.guard_at
	if motion.has_look_target:
		height = (character.global_position.y - motion.look_target.y) / (unit * get_size())
	var was_up: bool = _was_guarding
	_was_guarding = is_guarding()
	var before: GuardStance.Id = stance
	stance = GuardStance.at(height, stance if was_up else -1, rules)
	var goal: float = GuardStance.height_of(stance, rules) * unit
	if not (was_up and _was_guarding):
		guard_height = goal
	else:
		if stance != before:
			parry.shift(rules)
		guard_height = move_toward(guard_height, goal, rules.guard_speed * delta)
	character.stance_layer.height = guard_height / unit


## Brings the guard to a blow that is about to come in where its stance covers.
func _go_to_meet(delta: float) -> void:
	if is_guarding():
		for node: Node in get_tree().get_nodes_in_group(GROUP):
			var other: FighterBody = node as FighterBody
			if not is_against(other) or not other.is_about_to_land() or not is_facing(other):
				continue
			var landing: Landing = other.find_landing()
			var goal: Vector2 = landing.place
			var zone: BodyZone = find_zone_at(goal, GUARD_FRONT * 0.5)
			var kind: int = landing.kind
			if zone != null and covers(zone.id, goal, kind) and landing.is_near:
				_expect_blow(goal, other, delta)
	character.meeting.step(delta)


## Returns whether the weapon is on its way in a blow or will be at any moment.
func is_about_to_land() -> bool:
	var clip: ActionClip = character.get_action()
	if clip == null or not clip.strikes() or clip.strikes_with != ActionClip.Striker.WEAPON:
		return false
	var left: float = clip.strike_from + LANDS_AFTER - character.get_action_time()
	var is_over: bool = character.get_action_time() > clip.strike_to
	return left < SEES_BLOW and not is_over and not character.recoil.is_stopped()


## Sends the guard to just before the body, where a blow of [param other] at [param goal] is stopped.
func _expect_blow(goal: Vector2, other: FighterBody, delta: float) -> void:
	var unit: float = other.character.get_leg_length() * other.get_size()
	var from: Vector2 = other.character.global_position + Vector2(0.0, SHOULDER_AT * unit)
	var way: Vector2 = from.direction_to(goal)
	var place: Vector2 = goal
	# A drawn swing comes in flat at the height where it lands, or down from above.
	var back: Vector2 = way
	if rules.attacks.find_drawn(other.character.get_action()) != null:
		back = Vector2(signf(way.x), 0.0)
	for step: int in range(0, MEETS_WITHIN, 3):
		place = goal - back * step * get_size()
		if find_zone_at(place, character.get_guard_gap(), false) == null:
			break
	character.meeting.expect(place, way, delta)


## Falls over and gets up again. The last bit of that can be broken off with a roll or anything
## else. [param side] is the way they are thrown, -1 or 1, and [param pause] how long both are held
## still before. Returns false if this body has no way to fall.
func _fall_down(side: float, pause: float) -> bool:
	var clip: ActionClip = _find_fall()
	if clip == null:
		return false
	_broken_off = null
	character.play_action(clip)
	character.recoil.wait = pause
	character.recoil.out_of_control = clip.next_from
	character.pause_action(pause)
	down = clip.length + pause
	shove += side * rules.knockdown_push
	return true


func _find_fall() -> ActionClip:
	var drawn: ActionClip = character.definition.find_action(KNOCKDOWN)
	if drawn == null:
		return null
	if not _falls.has(drawn):
		_falls[drawn] = _quicken_fall(drawn)
	return _falls[drawn]


## Returns [param drawn] so that the fighter lies there and gets up as fast as the rules say. How they
## fall stays as it was drawn.
func _quicken_fall(drawn: ActionClip) -> ActionClip:
	var lands: float = 0.0
	var rises: float = 0.0
	for index: int in range(1, drawn.keys.size()):
		var key: ActionKey = drawn.keys[index]
		var before: ActionKey = drawn.keys[index - 1]
		if key.hips.is_equal_approx(before.hips) and is_equal_approx(key.spin, before.spin):
			lands = before.time
			rises = key.time
	if rises <= lands:
		return drawn
	var moved: Callable = func(time: float) -> float:
		var lies: float = clampf(inverse_lerp(lands, rises, time), 0.0, 1.0) * rules.lying_time
		return minf(time, lands) + lies + maxf(time - rises, 0.0) / rules.get_up_speed
	var clip: ActionClip = drawn.duplicate() as ActionClip
	var keys: Array[ActionKey] = []
	for key: ActionKey in drawn.keys:
		var other: ActionKey = key.duplicate() as ActionKey
		other.time = moved.call(key.time)
		keys.append(other)
	clip.keys = keys
	clip.length = moved.call(drawn.length)
	clip.next_from = clip.length - rules.breaks_off
	return clip


func _get_up(delta: float) -> void:
	steady = maxf(steady - delta, 0.0)
	_since_kick += delta
	down = maxf(down - delta, 0.0)
	var clip: ActionClip = character.get_action()
	if clip == null or clip.id != KNOCKDOWN:
		down = 0.0


## Lets a fighter who rolls through the others, until they are clear of them. Nobody stands on a head
## either: they come down beside it.
func _pass_through() -> void:
	if passes_others():
		for node: Node in get_tree().get_nodes_in_group(GROUP):
			var other: CharacterBody2D = (node as FighterBody)._body
			if other != _body and not other in _passing:
				_passing.append(other)
				_ignore(other, true)
		return
	var under: CharacterBody2D = _find_body_under()
	if under != null and not under in _passing:
		_passing.append(under)
		_ignore(under, true)
	for other: CharacterBody2D in _passing.duplicate():
		var is_gone: bool = not is_instance_valid(other)
		if is_gone or absf(other.global_position.x - _body.global_position.x) > CLEAR_OF * get_size():
			_passing.erase(other)
			if not is_gone:
				_ignore(other, false)
		else:
			_step_apart(other)


## Someone can stand where this fighter gets up again. The two then step apart.
func _pass_overlapping() -> void:
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var other: CharacterBody2D = (node as FighterBody)._body
		if other == null or other == _body or other in _passing:
			continue
		var gap: Vector2 = (other.global_position - _body.global_position).abs() / get_size()
		if gap.x < CLEAR_OF and gap.y < BODY_HEIGHT:
			_passing.append(other)
			_ignore(other, true)


## Makes room between this fighter and [param other], whom they came to stand in.
func _step_apart(other: CharacterBody2D) -> void:
	var gap: Vector2 = _body.global_position - other.global_position
	if absf(gap.y) > BODY_HEIGHT * get_size() or character.is_action_moving_body():
		return
	var side: float = signf(gap.x)
	if side == 0.0:
		side = 1.0 if _body.get_index() > other.get_index() else -1.0
	_body.move_and_collide(Vector2(side * APART_SPEED * _body.get_physics_process_delta_time(), 0.0))


## Stops the fighter a little in front of every opponent, however they move, unless they roll or dash.
## Nobody is pushed by someone who walks up to them. Two who are too near anyway drift apart.
func _keep_gap(delta: float) -> void:
	var moved: float = _body.global_position.x - _last_x
	_held_back = 0.0
	# A body that climbs collides with nothing.
	if _body.collision_mask != 0 and not passes_others():
		for node: Node in get_tree().get_nodes_in_group(GROUP):
			var other: FighterBody = node as FighterBody
			if is_against(other) and not other.is_dead() and not other.passes_others():
				_stay_clear_of(other, moved, delta)
	_last_x = _body.global_position.x


func _stay_clear_of(other: FighterBody, moved: float, delta: float) -> void:
	var size: float = (get_size() + other.get_size()) * 0.5
	var away: Vector2 = _body.global_position - other._body.global_position
	var missing: float = rules.fighting_gap * size - absf(away.x)
	if missing <= 0.0 or absf(away.y) > GAP_HEIGHT * size or other._body.collision_mask == 0:
		return
	var side: float = signf(away.x)
	if side == 0.0:
		side = 1.0 if _body.get_index() > other._body.get_index() else -1.0
	var back: float = maxf(-moved * side, 0.0)
	if not character.is_action_moving_body():
		back = maxf(back, APART_SPEED * delta)
	_body.move_and_collide(Vector2(side * minf(back, missing), 0.0))
	if _body.velocity.x * side < 0.0:
		_held_back = _body.velocity.x
		# Whoever follows someone goes on as fast as they do.
		_body.velocity.x = -side * minf(absf(_held_back), maxf(-other.get_velocity().x * side, 0.0))


## Returns whoever this fighter stands on, or null.
func _find_body_under() -> CharacterBody2D:
	for index: int in _body.get_slide_collision_count():
		var touched: KinematicCollision2D = _body.get_slide_collision(index)
		var other: CharacterBody2D = touched.get_collider() as CharacterBody2D
		if other != null and touched.get_normal().y < -0.1:
			if other.global_position.y - _body.global_position.y > BODY_HEIGHT * 0.5 * get_size():
				return other
	return null


func _ignore(other: CharacterBody2D, is_ignored: bool) -> void:
	if is_ignored:
		_body.add_collision_exception_with(other)
		other.add_collision_exception_with(_body)
	else:
		_body.remove_collision_exception_with(other)
		other.remove_collision_exception_with(_body)


## Returns true while the weapon is on its way in a blow.
func is_swinging() -> bool:
	var clip: ActionClip = character.get_action()
	if clip == null or not clip.strikes() or clip.strikes_with != ActionClip.Striker.WEAPON:
		return false
	var time: float = character.get_action_time()
	return time >= clip.strike_from and time <= clip.strike_to and not character.recoil.is_stopped()


## Returns whether this fighter and [param other] strike at each other with the same kind of blow at
## the same time, so that the weapons meet and neither blow lands.
func clashes_with(other: FighterBody) -> bool:
	var kind: int = _get_clashing_kind()
	if kind < 0 or kind != other._get_clashing_kind():
		return false
	var way: float = other.character.global_position.x - character.global_position.x
	return way * character.get_facing() > 0.0 and way * other.character.get_facing() < 0.0


## Returns the kind of the weapon blow that strikes now or in a moment, or -1.
func _get_clashing_kind() -> int:
	var clip: ActionClip = character.get_action()
	if clip == null or not clip.strikes() or clip.moves_shield or finisher != null:
		return -1
	if clip.strikes_with != ActionClip.Striker.WEAPON or character.recoil.is_stopped():
		return -1
	var left: float = (clip.strike_from - character.get_action_time()) / clip.speed
	var is_over: bool = character.get_action_time() > clip.strike_to
	return -1 if is_over or left > rules.clash_window else rules.attacks.kind_of(clip)


## Throws the weapons of this fighter and [param other] off each other at [param place]. Both slide
## back, neither is hurt, and both can act again at the same moment.
func clash(other: FighterBody, place: Vector2) -> void:
	_bounce_off(other)
	other._bounce_off(self)
	if _splatter != null:
		_splatter.spark(place, Vector2(-150.0, -130.0), 12)
		_splatter.spark(place, Vector2(150.0, -130.0), 12)
	_show_cue(place, FightCues.PARRY, 22.0, "Clash")
	clashed.emit(place)
	other.clashed.emit(place)


func _bounce_off(other: FighterBody) -> void:
	combo.stop()
	var clip: ActionClip = character.get_action()
	var recoil: WeaponRecoil = character.recoil
	recoil.wait = rules.clash_pause
	recoil.flight = rules.clash_flight
	recoil.out_of_control = rules.clash_time
	if rules.attacks.kind_of(clip) == AttackBook.Kind.OVERHEAD:
		recoil.turn_speed = rules.clash_turn
	elif rules.attacks.is_swipe(character.definition, clip):
		recoil.turn_speed = -rules.clash_turn
	elif rules.attacks.kind_of(clip) == AttackBook.Kind.UNDERHAND:
		recoil.turn_speed = -rules.clash_turn
	else:
		# Two points slide off each other and up.
		recoil.turn_speed = rules.clash_turn * 0.6
	recoil.shift_speed = Vector2(-WeaponRecoil.FASTEST_SHIFT, 0.0)
	character.pause_action(rules.clash_pause + rules.clash_flight)
	_broken_off = clip
	shove = signf(character.global_position.x - other.character.global_position.x) * rules.clash_push


## Leaves the fighter open after [param clip] bounced off something with [param strength],
## from 0 to 1. The next blow comes later than if it had not. After one that [param blocker] blocked, they can
## strike first, but only a light blow, see [method _see_heavy].
func lose_control(clip: ActionClip, strength: float, blocker: FighterBody = null) -> void:
	var was_blocked: bool = blocker != null
	blocked_by = blocker
	if was_blocked:
		combo.stop()
	var free_from: float = clip.next_from if clip.next_from > 0.0 else clip.length
	var seconds: float = maxf(free_from - character.get_action_time(), 0.0) / clip.speed
	seconds += lerpf(rules.opening.x, rules.opening.y, strength)
	character.recoil.wait = rules.hit_pause
	character.recoil.out_of_control = seconds
	character.recoil.flight = lerpf(rules.flight.x, rules.flight.y, strength)
	if was_blocked:
		var is_heavy: bool = AttackBook.is_heavy(rules.attacks.kind_of(clip))
		var least: float = rules.blocked_time.y if is_heavy else rules.blocked_time.x
		character.recoil.out_of_control = maxf(seconds, least)
		character.recoil.flight = rules.blocked_flight
		# A kick does not stun them either, or a heavy blow could follow that.
		steady = maxf(steady, character.recoil.out_of_control)
	character.pause_action(character.recoil.flight + rules.hit_pause)
	_broken_off = clip


## Pays for a blow, of [param strength] from 0 to 1, that [param by] parried: it leaves the fighter reeling
## and wide open.
func be_parried(by: FighterBody, strength: float) -> void:
	_stagger_for(rules.parried_time, rules.parry_pause, rules.parried_clip)
	parried_by = by
	character.recoil.flight = lerpf(rules.flight.x, rules.flight.y, strength)
	_pay(rules.parried_cost)


func _stagger_for(seconds: float, pause: float, with: ActionClip = null) -> void:
	combo.stop()
	_broken_off = null
	parried_by = null
	blocked_by = null
	var clip: ActionClip = with if with != null else character.definition.find_action(STAGGER)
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


## Takes [param cost] from its stamina, as when its blow was blocked.
func tire(cost: float) -> void:
	_pay(cost)


## Returns whether the fighter ran out of stamina and has not caught their breath yet.
func is_winded() -> bool:
	var stamina: Stamina = _body.get(&"stamina") as Stamina
	return stamina != null and stamina.is_out_of_breath


func _regain(gain: float) -> void:
	var stamina: Stamina = _body.get(&"stamina") as Stamina
	if stamina != null:
		stamina.regain(gain, _body.get(&"stamina_rules") as StaminaRules)


## Whoever was blocked sees a heavy blow of the one who blocked them coming and gets hold of themselves in time to
## block or dodge it.
func _see_heavy() -> void:
	if not is_instance_valid(blocked_by) or not character.recoil.is_stopped():
		blocked_by = null
		return
	var left: float = maxf(blocked_by.get_heavy_time() - rules.heavy_warning, 0.0)
	character.recoil.out_of_control = minf(character.recoil.out_of_control, left)


## Returns in how many seconds the heavy blow lands that the fighter strikes now, or INF without one.
func get_heavy_time() -> float:
	var clip: ActionClip = character.get_action()
	if clip == null or not AttackBook.is_heavy(rules.attacks.kind_of(clip)):
		return INF
	if finisher != null:
		return finisher.get_time_left()
	var left: float = (clip.strike_from - character.get_action_time()) / clip.speed
	return left if left > 0.0 else INF


## Ends whatever keeps the fighter from acting, such as a kick that stunned them.
func come_to() -> void:
	if not is_staggered():
		return
	character.recoil.out_of_control = 0.0
	var clip: ActionClip = character.get_action()
	if clip != null and not clip.strikes() and clip.kind != ActionClip.Kind.DEFENSE:
		character.stop_action()


func _step_recoil(delta: float) -> void:
	var recoil: WeaponRecoil = character.recoil
	var clip: ActionClip = character.get_action()
	if recoil.flight > 0.0 and _broken_off != null and clip != _broken_off:
		# Something else, such as staggering, took over.
		recoil.flight = 0.0
	var is_pulled_in: bool = recoil.step(delta)
	var is_fading: bool = is_pulled_in or (recoil.flight <= 0.0 and recoil.is_stopped())
	if clip != null and clip == _broken_off and is_fading:
		if is_pulled_in and recoil.out_of_control >= rules.blocked_clip.lead_out():
			character.play_action(rules.blocked_clip)
			return
		if is_pulled_in:
			character.stop_action()
		# It fades from where it was stopped, instead of going on toward the opponent.
		character.hold_action_back(delta * clip.speed)
	elif clip != null and clip.strikes() and recoil.get_drag() > 0.0:
		character.hold_action_back(delta * clip.speed * recoil.get_drag())


## Chips and sparks where a weapon hits stone.
func show_stone_hit(blow: Blow) -> void:
	_pause_self(rules.hit_pause)
	if _splatter != null:
		_splatter.spark(blow.point, blow.normal * 230.0 + Vector2(0.0, -40.0), 10)
	hit_stone.emit(blow)


func _pause_self(seconds: float) -> void:
	character.pause_action(seconds)


## Takes a blow that landed.
func take(blow: Blow) -> void:
	if is_dead():
		return
	if finisher != null:
		# They were still winding up for it.
		finisher.break_off()
	blow.defender = self
	if _is_guarding_against(blow):
		if blow.kind == AttackBook.Kind.KICK:
			_break_guard(blow)
			return
		character.meeting.catch_at(blow.point, blow.along, rules.hit_pause)
		character.refresh()
		if parry.window > 0.0:
			_parry(blow)
		else:
			_block(blow)
		return
	if blow.on != Blow.On.BODY:
		# Both were striking.
		_block(blow)
		return
	if blow.attacker != null:
		blow.attacker.combo.land(blow.clip, self)
	var was_open: bool = is_open()
	var is_in_back: bool = blow.attacker != null and not is_facing(blow.attacker) and not is_down()
	var goes_on: bool = blow.attacker != null and blow.attacker.combo.get_next() >= 0
	# Whoever parried them, or got through a full combo, knocks them down.
	var is_counter: bool = (
		parried_by != null
		and blow.attacker == parried_by
		and blow.kind != AttackBook.Kind.KICK
		and not (goes_on and blow.attacker.combo.began_with_block())
	)
	var is_finisher: bool = blow.attacker != null and blow.attacker.combo.is_finisher(blow.clip)
	if is_finisher and blow.attacker.combo.is_strong():
		blow.cut *= rules.finisher_damage
		blow.stab *= rules.finisher_damage
		blow.blunt *= rules.finisher_damage
	var on_armor: bool = (
		vitals.armor[blow.zone] > 0.0 and character.is_on_armor(blow.zone, blow.point)
	)
	var outcome: Vitals.Outcome = vitals.take(blow, on_armor, rules)
	if on_armor and not outcome.armor_broke:
		if outcome.stopped >= blow.total() * rules.armor_holds:
			blow.bounce = rules.armor_bounce
	if blow.bounce < 0.0 and _is_ram(blow):
		blow.bounce = rules.body_bounce
	if goes_on or rules.attacks.find_drawn(blow.clip) != null:
		# It plays to its end, so that the next blow of a combo can follow.
		blow.bounce = -1.0
	_pause(blow, rules.hit_pause)
	_show_blow(blow, outcome, on_armor)
	var is_armor_hit: bool = on_armor and outcome.stopped > outcome.health_lost
	character.flash(blow.zone, ARMOR_FLASH if is_armor_hit else HIT_FLASH)
	if is_finisher:
		_show_cue(
			blow.point, FightCues.HIT, WOUND_SIZE, "Full combo", FightCues.Shape.FINISH, blow.direction
		)
	else:
		var word: String = "Armor" if is_armor_hit else ""
		if is_counter:
			word = "Knocked down"
		elif is_in_back:
			word = "In the back"
		_show_cue(
			blow.point,
			FightCues.ARMOR if is_armor_hit else FightCues.HIT,
			30.0 if is_counter else 16.0 if is_armor_hit else WOUND_SIZE,
			word,
			FightCues.Shape.RING if is_armor_hit and not is_counter else FightCues.Shape.BURST,
			blow.direction
		)
	if outcome.severed:
		_lose_limb(blow)
	if outcome.died:
		_die(blow.direction * blow.push * 1.5, blow.zone, blow.point)
	elif blow.kind == AttackBook.Kind.KICK and not is_down():
		shove = signf(blow.direction.x) * rules.kick_push
		if steady <= 0.0:
			_be_stunned(blow)
		else:
			_flinch()
		if goes_on:
			_go_to_next_spot(blow.attacker)
	elif is_down():
		shove += blow.direction.x * blow.push * 0.5
	elif is_counter or is_finisher:
		_push_back(blow)
		combo.stop()
		parried_by = null
		_fall_down(signf(blow.direction.x), rules.hit_pause)
	else:
		_push_back(blow)
		if not goes_on and not is_in_back and not was_open:
			_make_space(blow)
		if is_in_back and steady <= 0.0:
			_stumble()
		else:
			_flinch()
		if goes_on:
			_go_to_next_spot(blow.attacker)
	if not was_open and blow.attacker != null and blow.kind != AttackBook.Kind.KICK:
		blow.attacker.recover_from(blow)
	was_hit.emit(blow, outcome, false)


## Gets the fighter out of easy reach of whoever hit them.
func _make_space(blow: Blow) -> void:
	if blow.attacker == null:
		return
	var away: float = character.global_position.x - blow.attacker.character.global_position.x
	var side: float = signf(away) if away != 0.0 else signf(blow.direction.x)
	shove = side * rules.hit_push * blow.knockback
	_pusher = blow.attacker


## Thrown back by a blow of a combo, to where the next one of [param attacker] lands. Their own steps bring
## them there.
func _go_to_next_spot(attacker: FighterBody) -> void:
	var gap: float = character.global_position.x - attacker.character.global_position.x
	var side: float = signf(gap) if gap != 0.0 else attacker.character.get_facing()
	var way: float = attacker.combo.find_next_spot() - absf(gap)
	way = clampf(way, rules.combo_push.x, rules.combo_push.y)
	var clip: ActionClip = character.get_action()
	if clip != null and character.get_facing() != side:
		# A stagger already takes them some of the way, or even too far.
		var steps: float = DrawnBlow.travel(clip, character.get_action_time(), clip.length)
		way += steps * character.get_leg_length() / 100.0 * get_size()
	shove = side * signf(way) * sqrt(2.0 * rules.push_friction * absf(way))
	_pusher = attacker


## Leaves the fighter open for a moment after [param blow] landed, so that no blow follows before the
## other one can do something. It ends as it was drawn meanwhile. A blow at someone who was open, such
## as after they were blocked, does not do that: whoever earned it can go on.
func recover_from(blow: Blow) -> void:
	var is_heavy: bool = AttackBook.is_heavy(blow.kind)
	var seconds: float = rules.landed_time.y if is_heavy else rules.landed_time.x
	character.open_for = maxf(character.open_for, seconds)


## Returns whether [param blow] pushes something blunt straight ahead, which can't go through.
func _is_ram(blow: Blow) -> bool:
	return (
		blow.kind == AttackBook.Kind.THRUST
		and blow.blunt > blow.cut + blow.stab
		and not rules.attacks.is_swipe(blow.attacker.character.definition, blow.clip)
	)


## A kick that is not blocked leaves the fighter open for a moment. It can't do that again right
## away, so nobody is kicked forever.
func _be_stunned(blow: Blow) -> void:
	_stagger_for(rules.stun_time, rules.hit_pause)
	steady = rules.stun_time + rules.steady_time
	_show_cue(blow.point, FightCues.BREAK, 20.0, "Stunned")
	_let_kick_back(blow)


func _stumble() -> void:
	_stagger_for(rules.stumble_time, rules.hit_pause)
	steady = rules.stumble_time + rules.steady_time


## Gives whoever took the kick [param blow] a chance to kick back. Nobody can do that to one that came back.
func _let_kick_back(blow: Blow) -> void:
	if blow.clip != rules.attacks.find_kick_back(blow.attacker.character.definition):
		_since_kick = 0.0
		_kicked_by = blow.attacker


## Call this when the kick button is pressed. Someone who was kicked a moment ago gets out of the stun and
## kicks back at once. Too early or too late, they stay stunned and have no other try. Returns whether it
## worked.
func kick_back() -> bool:
	var since: float = _since_kick
	_since_kick = INF
	if since < rules.kick_back_window.x or since > rules.kick_back_window.y or is_dead():
		return false
	var clip: ActionClip = rules.attacks.find_kick_back(character.definition)
	if clip == null or not _body.is_on_floor():
		return false
	character.recoil.reset()
	character.open_for = 0.0
	character.unguarded_for = 0.0
	shove = 0.0
	character.play_action(clip, character.get_facing())
	_show_cue(get_zone_place(BodyZone.Id.TORSO), FightCues.PARRY, 26.0, "Kick back!")
	return true


## Whoever is hit first loses the blow they were striking.
func _flinch() -> void:
	combo.stop()
	var clip: ActionClip = character.get_action()
	if is_guarding() or clip != null and clip.id == KNOCKDOWN:
		return
	if clip != null and clip.strikes():
		character.stop_action()
	_broken_off = null
	character.recoil.wait = maxf(character.recoil.wait, rules.hit_pause)
	character.recoil.out_of_control = maxf(character.recoil.out_of_control, rules.flinch_time)


## Returns whether the guard that is up stops [param blow].
func will_block(blow: Blow) -> bool:
	return blow.kind != AttackBook.Kind.KICK and _is_guarding_against(blow)


## A guard stops what comes from the front at a part of the body that its stance covers. A kick finds
## every guard.
func _is_guarding_against(blow: Blow) -> bool:
	if not is_guarding():
		return false
	var is_covered: bool = blow.on != Blow.On.BODY or covers(blow.zone, blow.point, blow.kind)
	if blow.stopped_by >= 0:
		is_covered = stance == blow.stopped_by
	elif blow.kind == AttackBook.Kind.THRUST and rules.attacks.find_drawn(blow.clip) != null:
		# It is drawn for one height, and only the stance for that stops it, whatever it touches.
		var by: CharacterDefinition = blow.attacker.character.definition
		is_covered = stance == rules.attacks.zone_of(by, blow.clip, stance)
	elif not is_covered:
		is_covered = _covers_aim_of(blow)
	if blow.kind != AttackBook.Kind.KICK and not is_covered:
		return false
	return is_facing(blow.attacker)


## Returns whether the guard is up where [param blow] is aimed, if it is about to touch something else
## right beside that, or an arm on its way there. The guard stops it before it gets to either.
func _covers_aim_of(blow: Blow) -> bool:
	var goal: Vector2 = blow.attacker.get_aim()
	var is_arm: bool = blow.zone in BodyZone.WEAPON_ARM or blow.zone in BodyZone.SHIELD_ARM
	if goal.distance_to(blow.point) > (ARM_ROOM if is_arm else ZONE_ROOM) * get_size():
		return false
	var aimed: BodyZone = find_zone_at(goal, ZONE_ROOM, false)
	return aimed != null and covers(aimed.id, goal, blow.kind)


## Throws the weapon back. Whoever swung it finds out from [member Blow.result].
func _parry(blow: Blow) -> void:
	blow.result = Blow.Result.PARRIED
	blow.bounce = rules.parry_bounce
	parry.reset()
	var outcome: Vitals.Outcome = Vitals.Outcome.new()
	outcome.stopped = blow.total()
	_pause(blow, rules.parry_pause)
	_regain(rules.parry_breath)
	combo.start_with_block(true)
	if _splatter != null:
		_splatter.spark(blow.point, blow.normal * 380.0 + Vector2(0.0, -110.0), 40)
	character.flash_guard(PARRY_FLASH, rules.parry_pause, blow.on == Blow.On.SHIELD)
	_show_cue(blow.point, FightCues.PARRY, 44.0, "Parry!", FightCues.Shape.STAR)
	was_hit.emit(blow, outcome, true)


## A kick opens the guard, whatever its height.
func _break_guard(blow: Blow) -> void:
	blow.result = Blow.Result.BROKE_GUARD
	blow.attacker.combo.land(blow.clip, self)
	parry.reset()
	_push_shield(blow)
	blow.attacker.character.pause_action(rules.hit_pause)
	_stagger_for(rules.broken_time, rules.hit_pause)
	steady = rules.broken_time + rules.steady_time
	_pay(rules.broken_cost)
	shove = signf(blow.direction.x) * rules.broken_push
	if blow.attacker.combo.get_next() >= 0:
		_go_to_next_spot(blow.attacker)
	_show_cue(blow.point, FightCues.BREAK, 20.0, "Guard broken")
	_let_kick_back(blow)
	was_hit.emit(blow, Vitals.Outcome.new(), true)


func _show_cue(
	place: Vector2,
	color: Color,
	size: float,
	word: String = "",
	shape: FightCues.Shape = FightCues.Shape.RING,
	way: Vector2 = Vector2.RIGHT
) -> void:
	var cues: FightCues = FightCues.find(self)
	if cues != null:
		cues.show_cue(place, color, size * get_size(), word, shape, way)


## Leaves the fighter open after a blow that touched nothing. It ends as it was drawn, but only a block
## can cut it short, so whoever is ready can strike back. With [param goes_on] the next blow of a combo plays by now.
func miss(place: Vector2, goes_on: bool = false) -> void:
	_show_cue(place, FightCues.MISS, 5.0, "Miss")
	if goes_on:
		return
	var clip: ActionClip = character.get_action()
	if clip == null or not clip.strikes():
		return
	var is_heavy: bool = AttackBook.is_heavy(rules.attacks.kind_of(clip))
	combo.miss()
	character.open_for = rules.missed_time.y if is_heavy else rules.missed_time.x
	var left: float = maxf(clip.length - character.get_action_time(), 0.0) / clip.speed
	character.unguarded_for = minf(rules.missed_guard_time.y if is_heavy else rules.missed_guard_time.x, left)


## Returns whether the fighter struck and missed, or was blocked, and can't do anything yet.
func is_open() -> bool:
	return character.open_for > 0.0 or character.recoil.is_stopped()


func _block(blow: Blow) -> void:
	var is_weak: bool = is_guarding() and is_winded()
	blow.result = Blow.Result.BLOCKED
	blow.was_guarded = is_guarding()
	# Both weapons rest against each other for an instant before they give way.
	character.recoil.wait = rules.hit_pause
	character.hit_layer.wait = rules.hit_pause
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
	if is_guarding() and blow.attacker != null:
		_regain(rules.block_breath)
		combo.start_with_block()
		blow.attacker.tire(rules.blocked_cost)
	if is_guarding() or outcome.armor_broke:
		_pay(outcome.stopped * rules.guard_cost)
	if is_weak:
		outcome.health_lost = vitals.take_through_block(blow, rules)
		character.flash(blow.zone, HIT_FLASH)
	var word: String = "Tired block" if is_weak else "Blocked"
	if is_guarding() and not is_weak and not outcome.armor_broke:
		character.flash_guard(BLOCK_FLASH, rules.hit_pause, on_shield)
		var ahead: Vector2 = Vector2(character.get_facing(), 0.0)
		_show_cue(blow.point, FightCues.BLOCK, 30.0, word, FightCues.Shape.WALL, ahead)
	else:
		var color: Color = FightCues.BREAK if is_weak or outcome.armor_broke else FightCues.BLOCK
		_show_cue(blow.point, color, 15.0, "Shield broken" if outcome.armor_broke else word)
	_pause(blow, rules.hit_pause)
	var side: float = signf(blow.direction.x)
	shove += side * blow.push * (1.0 if is_weak else rules.guarded_push)
	if is_weak:
		shove = side * maxf(shove * side, rules.tired_block_push)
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
	var bone: Node2D = character.get_bone(character.get_zone_bone(blow.zone))
	var to_rig: Transform2D = character.get_rig_root().global_transform.affine_inverse()
	character.hit_layer.knock(
		bone.name,
		character.get_parents_of(bone.name),
		to_rig.basis_xform(blow.point - bone.global_position),
		to_rig.basis_xform(blow.direction * blow.push)
	)
	var sideways: float = blow.direction.x
	if AttackBook.is_heavy(blow.kind) and blow.attacker != null:
		var away: float = character.global_position.x - blow.attacker.character.global_position.x
		sideways = signf(away) * maxf(absf(sideways), rules.heavy_sideways)
	shove += sideways * blow.push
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
	if not bleeds:
		if _splatter != null:
			_splatter.chip(blow.point, blow.direction * 170.0 + Vector2(0.0, -70.0), clampi(roundi(wounds * 0.4), 4, 14))
		return
	if not Gore.has_blood():
		if _splatter != null:
			var count: int = clampi(roundi(wounds * 0.4), 4, 14)
			_splatter.puff(blow.point, blow.direction * 110.0 + Vector2(0.0, -40.0), count)
		return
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
	if Gore.cuts_off_limbs():
		LoosePiece.create(character, character.take_limb(zone.id), _fling(blow), spin)
		_spurts[zone.id] = SPURT_TIME
		_spurt_time = 0.0
	else:
		_drop_held(zone.id, blow, spin)
		character.let_limb_hang(zone.id)
	if _splatter != null and bleeds:
		_splatter.bleed(blow.point, blow.direction * 330.0 + Vector2(0.0, -120.0), 36, 1.3, 1.6)
	var definition: CharacterDefinition = character.definition
	if BodyZone.WEAPON_ARM.has(zone.id):
		_disable(definition.get_weapon_actions(false))
		_disable([definition.find_action(&"throw")])
		definition.disabled_actions += [AttackBook.NO_WEAPON_ARM] as Array[StringName]
	elif BodyZone.SHIELD_ARM.has(zone.id):
		vitals.shield = 0.0
		_disable(definition.get_shield_actions(false))
		definition.disabled_actions += [AttackBook.NO_OFF_ARM] as Array[StringName]
	var playing: ActionClip = character.get_action()
	if playing != null and not (is_guarding() and _can_still_block(playing)):
		character.stop_action()


## Lets go of what the arm that [param zone] belongs to holds.
func _drop_held(zone: int, blow: Blow, spin: float) -> void:
	if BodyZone.WEAPON_ARM.has(zone):
		LoosePiece.create(character, character.take_weapon(), _fling(blow), spin)
	elif BodyZone.SHIELD_ARM.has(zone):
		LoosePiece.create(character, character.take_shield(), _fling(blow), spin)


## Shows what already happened the way the player wants to see it now. See [constant Gore.GROUP].
func follow_gore() -> void:
	if vitals == null or character.get_rig_root() == null:
		return
	if not Gore.cuts_off_limbs():
		_spurts.clear()
		character.reattach_limbs()
	if not Gore.has_blood():
		character.wipe_blood()
	character.refresh()


## Returns whether what [param clip] blocks with is still there.
func _can_still_block(clip: ActionClip) -> bool:
	return clip == rules.attacks.find_guard(character.definition)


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
	steady = 0.0
	for parts: Array[BodyPart] in [character.take_weapon(), character.take_shield()]:
		LoosePiece.create(
			character, parts, push * 0.4 + Vector2(0.0, -90.0), randf_range(-6.0, 6.0)
		)
	# Nothing keeps them up any more.
	for parts: Array[BodyPart] in character.take_floating():
		LoosePiece.create(
			character,
			parts,
			get_velocity() + push * randf_range(0.1, 0.3) + Vector2(0.0, randf_range(-70.0, -20.0)),
			randf_range(-4.0, 4.0)
		)
	var missing: Array[StringName] = []
	for gone: BodyZone in BodyZone.all():
		if character.is_cut_off(gone.id):
			missing.append(gone.bone)
	_ragdoll = Ragdoll.create(
		character, missing, get_velocity(), character.get_zone_bone(zone), push, point
	)
	character.hit_layer.ragdoll = _ragdoll
	if _ragdoll == null:
		character.play_action_by_id(COLLAPSE)
	else:
		_ragdoll.is_armored = get_burden() > SoundLevels.HEAVY_ARMOR
	shove = 0.0
	_body.collision_layer = 0
	died.emit()


func _start_over() -> void:
	if is_instance_valid(_ragdoll):
		_ragdoll.queue_free()
	_ragdoll = null
	end_chase()
	_spurts.clear()
	_cracked = 0
	shove = 0.0
	down = 0.0
	steady = 0.0
	_since_kick = INF
	lock.reset()
	vitals = Vitals.new(
		rules, character.armor_strengths, character.has_shield(), get_most_health()
	)
	for zone: int in BodyZone.COUNT:
		if not character.has_zone(zone):
			vitals.leave_out(zone)
	_body.collision_layer = _layer
	_pass_overlapping()
	restored.emit()


## Blood that keeps coming: spurts from stumps and drips from wounds.
func _show_bleeding(delta: float) -> void:
	if _splatter == null or not bleeds:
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
