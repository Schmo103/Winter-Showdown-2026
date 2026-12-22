class_name BlowFinder
extends Node
## Finds out what the blows of a fighter hit, and hands them to the [FighterBody] they hit.
##
## Put it beside the [FighterBody]. It follows the weapon through everything it passed since
## the last tick. A guard at the right height, or a weapon that strikes too, stops it if it gets
## there first. Of all it touches on its way, the blow lands on what is nearest to the mouse.
## The damage comes from how fast the weapon went right there: near the tip of a swing
## a lot, near the grip little. It needs no physics shapes, only where the bones are.

## The weapon goes no further than this, in pixels, in one piece of its way.
const STEP: float = 4.0
const MOST_STEPS: int = 28
## Half the thickness of a weapon, in character pixels.
const HALF_BLADE: float = 2.5
## A touch this near to the mouse is taken at once. Otherwise the blow goes on until it
## has not got nearer for a few ticks.
const GOOD_AIM: float = 2.0
const PATIENCE: int = 3
## Height of the shoulders, where the line of aim starts, in leg lengths.
const SHOULDERS: float = 1.5
## Place aimed at when there is no mouse, in leg lengths in front of the shoulder.
const STRAIGHT_AHEAD: float = 1.2
## Bodies further away than this are left out, in leg lengths from the attacker.
const REACH: float = 5.0
## How near a weapon has to come to a shield or another weapon, in character pixels, on top of
## how wide those are.
const SHIELD_ROOM: float = 3.0
const PARRY_ROOM: float = 5.0
## Slower than this into a shield or a weapon, in pixels per second, is no blow yet.
const SLOWEST_PARRY: float = 200.0
const WALL_MASK: int = 1
## Speed that a weapon passes on to the one it hits.
const PASSED_ON: float = 0.35
## Share of the force of a blow's fastest moment that it still has at its end.
const KEPT_FORCE: float = 0.75
## Share of a bounce that shows when a blow glances off.
const GLANCE: float = 0.3

@export var body: FighterBody

var _hit: Array[int] = []
var _last_lines: Array[PackedVector2Array] = []
var _last_time: float = 0.0
## The fastest that the tip has been in this blow, in pixels per second.
var _top_speed: float = 0.0
## The best touch so far of each body that is being hit.
var _touches: Dictionary[FighterBody, Touch] = {}


class Touch:
	extends RefCounted
	var blow: Blow
	## How much worse than the best possible place to hit it is.
	var miss: float
	## Ticks since the weapon last got nearer to the mouse.
	var waited: int = 0
	## When in the tick it was, from 0 to 1, and where the weapon was then.
	var share: float
	var blade: PackedVector2Array
	var turning: float
	var grip_speed: Vector2


func _init() -> void:
	# Looks at the pose of this tick, after the characters have moved.
	process_physics_priority = 10


func _ready() -> void:
	body.character.action_started.connect(func(_clip: ActionClip) -> void: _start_over())


func _physics_process(delta: float) -> void:
	var clip: ActionClip = body.character.get_action()
	if clip == null or not clip.strikes():
		_land_all()
		return
	var time: float = body.character.get_action_time()
	if body.character.recoil.is_stopped():
		_land_all()
		return
	var lines: Array[PackedVector2Array] = _get_lines(clip)
	if clip.is_striking(_last_time, time) and body.can_strike(clip):
		if time > _last_time and _last_lines.size() == lines.size():
			for index: int in lines.size():
				_top_speed = maxf(_top_speed, _last_lines[index][1].distance_to(lines[index][1]) / delta)
			_sweep(clip, lines, delta)
			if not body.character.recoil.is_stopped():
				_hit_walls(clip, lines, delta)
	else:
		_land_all()
	_last_lines = lines
	_last_time = time


## Returns what the clip hits with, from the grip to the tip. Of a weapon with two ends only the
## one that is aimed counts, and a flail hits with all of its chain.
func _get_lines(clip: ActionClip) -> Array[PackedVector2Array]:
	var lines: Array[PackedVector2Array] = body.character.get_striking_lines().slice(0, 1)
	var is_swung: bool = clip.strikes_with == ActionClip.Striker.WEAPON and not clip.moves_shield
	if is_swung and not lines.is_empty():
		var weapon: PackedVector2Array = body.character.get_weapon_line()
		if not weapon.is_empty():
			lines[0][0] = weapon[0]
	return lines


func _start_over() -> void:
	_land_all()
	_hit.clear()
	_last_lines.clear()
	_last_time = 0.0
	_top_speed = 0.0


func _land_all() -> void:
	for target: FighterBody in _touches:
		if is_instance_valid(target):
			_hit.append(target.get_instance_id())
			_land(_touches[target], target)
	_touches.clear()


func _sweep(clip: ActionClip, lines: Array[PackedVector2Array], delta: float) -> void:
	var reach: float = body.character.get_leg_length() * body.get_size() * REACH
	for node: Node in get_tree().get_nodes_in_group(FighterBody.GROUP):
		var target: FighterBody = node as FighterBody
		if target == body or not target.can_be_hit() or _hit.has(target.get_instance_id()):
			continue
		var gap: Vector2 = target.character.global_position - body.character.global_position
		if gap.length() > reach:
			continue
		var found: Touch = null
		for index: int in lines.size():
			found = _nearer(found, _touch(clip, _last_lines[index], lines[index], target, delta))
		var before: Touch = _touches.get(target)
		if before == null:
			var stopped: Touch = _find_guard(clip, lines, target, delta)
			if stopped != null and (found == null or stopped.share <= found.share):
				_hit.append(target.get_instance_id())
				_land(stopped, target)
				return
		if found != null and (before == null or found.miss < before.miss - 0.5):
			_touches[target] = found
			if found.miss > GOOD_AIM:
				continue
		elif before == null:
			continue
		else:
			before.waited += 1
			if before.waited < PATIENCE:
				continue
		_hit.append(target.get_instance_id())
		var landed: Touch = _touches[target]
		_touches.erase(target)
		_land(landed, target)
		if body.character.recoil.is_stopped():
			return


func _nearer(one: Touch, other: Touch) -> Touch:
	if one == null or (other != null and other.miss < one.miss):
		return other
	return one


## Returns the touch of what stops the weapon before it gets to [param target], or null: the
## guard, if it covers the place the blow goes to, or a weapon that strikes too.
func _find_guard(
	clip: ActionClip, lines: Array[PackedVector2Array], target: FighterBody, delta: float
) -> Touch:
	var kind: AttackBook.Kind = body.rules.attacks.kind_of(clip)
	var on: Blow.On = Blow.On.WEAPON
	var guard: PackedVector2Array = []
	if target.is_guarding():
		if kind == AttackBook.Kind.KICK or target.covers(target.nearest_to(_find_mouse())):
			on = target.get_guard_side()
			guard = target.get_guard_line()
	elif target.is_swinging() and kind != AttackBook.Kind.KICK:
		guard = target.character.get_weapon_line()
	if guard.is_empty():
		return null
	var room: float = PARRY_ROOM * target.get_size()
	if on == Blow.On.SHIELD:
		room = SHIELD_ROOM * target.get_size() + target.character.get_shield_half_width()
	var best: Touch = null
	for index: int in lines.size():
		var from: PackedVector2Array = _last_lines[index]
		var to: PackedVector2Array = lines[index]
		var contact: WeaponContact = WeaponContact.find(from, to, guard, room, _steps(from, to))
		if contact == null or (best != null and best.share <= contact.share):
			continue
		var touch: Touch = _touch_at(contact, clip, from, to, target.get_velocity(), delta)
		if touch.blow.speed * touch.blow.directness() < SLOWEST_PARRY:
			# On its way out, or only leaning on it.
			continue
		touch.blow.on = on
		touch.blow.zone = BodyZone.Id.NEAR_FOREARM
		if on == Blow.On.SHIELD:
			touch.blow.zone = BodyZone.Id.FAR_FOREARM
		best = touch
	return best


func _touch_at(
	contact: WeaponContact,
	clip: ActionClip,
	from: PackedVector2Array,
	to: PackedVector2Array,
	other_speed: Vector2,
	delta: float
) -> Touch:
	var touch: Touch = Touch.new()
	touch.share = contact.share
	touch.blow = Blow.new()
	touch.blow.point = contact.point
	touch.blow.normal = contact.normal
	_measure(touch, clip, from, to, contact.blade, other_speed, delta)
	return touch


## Lets the weapon run into walls and the ground.
func _hit_walls(clip: ActionClip, lines: Array[PackedVector2Array], delta: float) -> void:
	if clip.strikes_with != ActionClip.Striker.WEAPON or clip.moves_shield:
		return
	var space: PhysicsDirectSpaceState2D = body.character.get_world_2d().direct_space_state
	for index: int in lines.size():
		var ray: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
			lines[index][0], lines[index][1], WALL_MASK
		)
		var hit: Dictionary = space.intersect_ray(ray)
		if hit.is_empty() or ClimbFinder.is_one_way(hit):
			continue
		var contact: WeaponContact = WeaponContact.new()
		contact.share = 1.0
		contact.blade = lines[index]
		contact.point = hit["position"]
		contact.normal = hit["normal"]
		var touch: Touch = _touch_at(
			contact, clip, _last_lines[index], lines[index], Vector2.ZERO, delta
		)
		if touch.blow.speed * touch.blow.directness() < body.rules.stone_speed:
			continue
		touch.blow.bounce = body.rules.stone_bounce
		body.show_stone_hit(touch.blow)
		_react(touch)
		return


func _land(touch: Touch, target: FighterBody) -> void:
	target.take(touch.blow)
	_react(touch)


## Makes the weapon do what its blow, now that it has landed, does to it.
func _react(touch: Touch) -> void:
	var blow: Blow = touch.blow
	var rules: CombatRules = body.rules
	var recoil: WeaponRecoil = body.character.recoil
	recoil.wait = rules.hit_pause
	if blow.bounce < 0.0:
		var is_blade: bool = blow.cut + blow.stab > blow.blunt
		recoil.slow(rules.blade_drag if is_blade else rules.blunt_drag, rules.drag_time)
		return
	var to_rig: Transform2D = body.character.get_rig_root().global_transform.affine_inverse()
	var blade: PackedVector2Array = to_rig * touch.blade
	var point: Vector2 = to_rig * blow.point
	var normal: Vector2 = to_rig.basis_xform(blow.normal).normalized()
	var speed: Vector2 = to_rig.basis_xform(blow.direction * blow.speed)
	var into: float = -speed.dot(normal)
	if blow.directness() < rules.glance_below and blow.result != Blow.Result.PARRIED:
		recoil.jolt(blade, point, normal * into * GLANCE)
		return
	var swings_weapon: bool = (
		blow.clip.strikes_with == ActionClip.Striker.WEAPON and not blow.clip.moves_shield
	)
	if swings_weapon:
		var lines: Array[PackedVector2Array] = _get_lines(blow.clip)
		var now: PackedVector2Array = to_rig * lines[0]
		recoil.turn += angle_difference(
			WeaponRecoil.angle_of(now), WeaponRecoil.angle_of(blade)
		)
		recoil.shift += (blade[0] - now[0]).limit_length(WeaponRecoil.LARGEST_SHIFT)
		recoil.strike(blade, point, normal, speed, touch.turning, touch.grip_speed, blow.bounce)
	else:
		recoil.shift_speed = (normal * into * blow.bounce).limit_length(WeaponRecoil.FASTEST_SHIFT)
	var strength: float = clampf(into * body.get_size() / rules.reference_speed, 0.0, 1.0)
	if blow.result == Blow.Result.PARRIED:
		body.be_parried(strength)
	else:
		body.lose_control(blow.clip, strength)
	body.shove += blow.normal.x * blow.push * rules.push_back


func _steps(from: PackedVector2Array, to: PackedVector2Array) -> int:
	var way: float = maxf(from[0].distance_to(to[0]), from[1].distance_to(to[1]))
	return clampi(ceili(way / STEP), 1, MOST_STEPS)


## Returns the best touch of [param target] while the weapon goes from [param from] to
## [param to], or null.
func _touch(
	clip: ActionClip,
	from: PackedVector2Array,
	to: PackedVector2Array,
	target: FighterBody,
	delta: float
) -> Touch:
	var steps: int = _steps(from, to)
	var size: float = target.get_size()
	var mouse: Vector2 = _find_mouse()
	var zones: Array[BodyZone] = []
	var places: Array[PackedVector2Array] = []
	for zone: BodyZone in BodyZone.all():
		var line: PackedVector2Array = target.get_zone_line(zone)
		if not line.is_empty():
			zones.append(zone)
			places.append(line)
	var best: Touch = null
	for step: int in range(1, steps + 1):
		var blade: PackedVector2Array = between(from, to, float(step) / steps)
		var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(mouse, blade[0], blade[1])
		for index: int in zones.size():
			var line: PackedVector2Array = places[index]
			var room: float = (zones[index].radius + HALF_BLADE) * size
			var point: Vector2 = nearest
			var middle: Vector2 = Geometry2D.get_closest_point_to_segment(point, line[0], line[1])
			if middle.distance_to(point) > room:
				# It may touch somewhere else.
				var near: PackedVector2Array = Geometry2D.get_closest_points_between_segments(
					blade[0], blade[1], line[0], line[1]
				)
				if near[0].distance_to(near[1]) > room:
					continue
				point = near[0]
				middle = near[1]
			var miss: float = point.distance_to(mouse) / size + zones[index].depth * 0.1
			if best != null and miss >= best.miss:
				continue
			best = Touch.new()
			best.miss = miss
			best.blow = Blow.new()
			best.blow.zone = zones[index].id
			best.blow.point = point
			best.blow.normal = middle.direction_to(point)
			best.blade = blade
			best.share = float(step) / steps
	if best != null:
		_measure(best, clip, from, to, best.blade, target.get_velocity(), delta)
		if best.blow.directness() <= 0.0:
			best.blow.normal = -best.blow.direction
	return best


## Works out what the weapon does where it touches.
func _measure(
	touch: Touch,
	clip: ActionClip,
	from: PackedVector2Array,
	to: PackedVector2Array,
	blade: PackedVector2Array,
	other_speed: Vector2,
	delta: float
) -> void:
	var blow: Blow = touch.blow
	var axis: Vector2 = blade[0].direction_to(blade[1])
	var length: float = maxf(blade[0].distance_to(blade[1]), 0.001)
	var share: float = clampf((blow.point - blade[0]).dot(axis) / length, 0.0, 1.0)
	var velocity: Vector2 = to[0].lerp(to[1], share) - from[0].lerp(from[1], share)
	velocity = velocity / delta - other_speed
	var rules: CombatRules = body.rules
	var weapon: WeaponDamage = rules.damage_of(body.character.definition, clip)
	blow.attacker = body
	blow.clip = clip
	# A blow that lands where it runs out of reach was slowed by the arm, not by a lack of force.
	var tip_speed: float = maxf(from[1].distance_to(to[1]) / delta, 1.0)
	blow.speed = velocity.length() * maxf(_top_speed * KEPT_FORCE / tip_speed, 1.0)
	blow.speed = minf(blow.speed, maxf(_top_speed, velocity.length()))
	blow.direction = velocity.normalized() if velocity != Vector2.ZERO else axis
	blow.kind = rules.attacks.kind_of(clip)
	var power: float = rules.speed_share(blow.speed) * rules.kind_damage[blow.kind]
	# An edge cuts across its length. A point stabs along it.
	var along: float = maxf(blow.direction.dot(axis), 0.0)
	var is_stab: bool = along > 0.7 and share > 0.5
	blow.stab = weapon.stab * power * along if is_stab else 0.0
	blow.cut = 0.0 if is_stab else weapon.cut * power * absf(blow.direction.cross(axis))
	blow.blunt = weapon.blunt * power
	blow.push = (
		rules.push * weapon.weight * rules.speed_share(blow.speed) * rules.kind_push[blow.kind]
	)
	var to_rig: Transform2D = body.character.get_rig_root().global_transform.affine_inverse()
	touch.blade = blade
	touch.grip_speed = to_rig.basis_xform(to[0] - from[0]) / delta
	touch.turning = (
		angle_difference(WeaponRecoil.angle_of(to_rig * from), WeaponRecoil.angle_of(to_rig * to))
		/ delta
	)


func _shoulder() -> Vector2:
	var unit: float = body.character.get_leg_length() * body.get_size()
	return body.character.global_position + Vector2(0.0, -SHOULDERS * unit)


## Returns where the blow is aimed. Without a mouse, that is straight ahead.
func _find_mouse() -> Vector2:
	var motion: MotionInput = body.character.motion
	if motion.has_look_target:
		return motion.look_target
	var unit: float = body.character.get_leg_length() * body.get_size()
	return _shoulder() + Vector2(body.character.get_facing() * unit * STRAIGHT_AHEAD, 0.0)


## Returns the weapon at [param share] of its way. It turns, so its tip goes along an arc.
static func between(
	from: PackedVector2Array, to: PackedVector2Array, share: float
) -> PackedVector2Array:
	var grip: Vector2 = from[0].lerp(to[0], share)
	var old: Vector2 = from[1] - from[0]
	var new: Vector2 = to[1] - to[0]
	var angle: float = lerp_angle(old.angle(), new.angle(), share)
	var length: float = lerpf(old.length(), new.length(), share)
	return PackedVector2Array([grip, grip + Vector2.from_angle(angle) * length])
