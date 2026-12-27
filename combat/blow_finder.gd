class_name BlowFinder
extends Node
## Finds out what the blows of a fighter hit, and hands them to the [FighterBody] they hit.
##
## Put it beside the [FighterBody]. It follows the weapon through everything it passed since
## the last tick, and the first thing it touches takes the blow, right there: a part of the
## body, an arm that is in the way, or a weapon. If the block of who is hit covers that part, it
## stops the blow just before. It needs no physics shapes, only where
## the bones are.

## The weapon goes no further than this, in pixels, in one piece of its way.
const STEP: float = 2.5
const MOST_STEPS: int = 32
## Half the thickness of a weapon, in character pixels.
const HALF_BLADE: float = 1.5
## A blow already counts before the strike of its clip begins, from this share of the wind-up on,
## once the weapon goes toward its goal at this speed, in pixels per second.
const EARLIEST: float = 0.65
const FAST: float = 450.0
## It goes on counting after the strike while the weapon has this share of its greatest speed.
const STILL_FAST: float = 0.4
## Bodies further away than this are left out, in leg lengths from the attacker.
const REACH: float = 5.0
## How near a weapon has to come to another one, in character pixels.
const CLASH_ROOM: float = 5.0
## The same for two blows of the same kind.
const MEETS_ROOM: float = 9.0
## The most ticks that a weapon which strikes a moment later catches up.
const MOST_TICKS_AHEAD: int = 14
## How far beside a part of the body the mouse still aims at it, and how far a blow goes on past a
## limb behind that part, in character pixels.
const AIM_ROOM: float = 3.0
const RIGHT_THERE: float = 26.0
## How often a stopped weapon is taken back a little, until it is that far away.
const MOST_STEPS_BACK: int = 5
## Share of that distance that will do.
const NEAR_ENOUGH: float = 0.7
## Share of its cut that a flat swipe has. It is quick and straight, so it does less than a swing.
const SWIPE_CUT: float = 0.72
## A weapon that turns further than this in a tick, in radians, did not turn but came past the viewer.
const TURNED_OVER: float = 2.4
## A flat swipe hits once it is this near to its line, in radians.
const LEVEL: float = 0.3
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
## Where the tip came nearest to its goal.
var _nearest: Vector2 = Vector2.INF
var _was_live: bool = false
var _touched_something: bool = false


class Touch:
	extends RefCounted
	var blow: Blow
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
	if body.finisher != null:
		# That decides by itself what it hits.
		_was_live = false
		_last_lines.clear()
		return
	if clip == null or not clip.strikes() or body.character.recoil.is_stopped():
		_finish()
		return
	var time: float = body.character.get_action_time()
	var lines: Array[PackedVector2Array] = _get_lines(clip)
	var is_new_place: bool = time > _last_time and _last_lines.size() == lines.size()
	if is_new_place and not lines.is_empty() and body.can_strike(clip):
		var speed: float = _last_lines[0][1].distance_to(lines[0][1]) / delta
		if _is_live(clip, time, lines[0][1], speed):
			_was_live = true
			var goal: Vector2 = body.get_aim()
			if lines[0][1].distance_to(goal) < _nearest.distance_to(goal):
				_nearest = lines[0][1]
			_top_speed = maxf(_top_speed, speed)
			_sweep(clip, lines, delta)
			if not body.character.recoil.is_stopped():
				_hit_walls(clip, lines, delta)
		elif time > clip.strike_from:
			_finish()
	_last_lines = lines
	_last_time = time


## Returns whether the weapon would hurt now. That is so while it is seen to swing, not only in
## the time that the clip calls its strike.
func _is_live(clip: ActionClip, time: float, tip: Vector2, speed: float) -> bool:
	if clip.is_striking(_last_time, time):
		return true
	if time < clip.strike_from:
		var goal: Vector2 = body.get_aim()
		var comes_nearer: bool = tip.distance_to(goal) < _last_lines[0][1].distance_to(goal)
		return time >= clip.strike_from * EARLIEST and comes_nearer and speed >= FAST
	return _was_live and speed >= maxf(_top_speed * STILL_FAST, FAST)


## Shows that a blow which is over touched nothing. With [param goes_on] the next one has begun already.
func _finish(goes_on: bool = false) -> void:
	# One that was broken off did not miss.
	if _was_live and not _touched_something and not body.character.recoil.is_stopped():
		body.miss(_nearest, goes_on)
	_was_live = false


## Returns what the clip hits with, from the grip to the tip. Of a weapon with two ends only the
## one that is aimed counts, a flail hits with all of its chain, and a wide head hits with its outer
## edge too.
func _get_lines(clip: ActionClip) -> Array[PackedVector2Array]:
	if clip.strikes_with == ActionClip.Striker.WEAPON and not clip.moves_shield:
		var lines: Array[PackedVector2Array] = body.character.get_blade_lines()
		# In a flat swipe the head lies flat too.
		var is_swipe: bool = body.rules.attacks.is_swipe(body.character.definition, clip)
		return lines.slice(0, 1) if is_swipe else lines
	return body.character.get_striking_lines().slice(0, 1)


func _start_over() -> void:
	_finish(true)
	_touched_something = false
	_hit.clear()
	_last_lines.clear()
	_last_time = 0.0
	_top_speed = 0.0
	_nearest = Vector2.INF


func _sweep(clip: ActionClip, lines: Array[PackedVector2Array], delta: float) -> void:
	var reach: float = body.character.get_leg_length() * body.get_size() * REACH
	for node: Node in get_tree().get_nodes_in_group(FighterBody.GROUP):
		var target: FighterBody = node as FighterBody
		if not body.is_against(target) or not target.can_be_hit() or _hit.has(target.get_instance_id()):
			continue
		if body.passes_over(target):
			continue
		var gap: Vector2 = target.character.global_position - body.character.global_position
		if gap.length() > reach:
			continue
		var clashes: bool = body.clashes_with(target)
		if clashes and _clash(lines, target):
			return
		var first: Touch = null
		for index: int in lines.size():
			first = _sooner(first, _find_weapon(clip, lines, index, target, delta))
			first = _sooner(first, _find_part(clip, lines, index, target, delta))
		if first == null:
			continue
		_hit.append(target.get_instance_id())
		if clashes:
			_meet_early(first, target)
			return
		_land(first, target)
		if body.character.recoil.is_stopped():
			return


## Lets the weapons of two blows of the same kind bounce off each other once they are near. Returns
## whether they did.
func _clash(lines: Array[PackedVector2Array], target: FighterBody) -> bool:
	var other: PackedVector2Array = target.character.get_weapon_line()
	if other.is_empty():
		return false
	for line: PackedVector2Array in lines:
		var near: PackedVector2Array = Geometry2D.get_closest_points_between_segments(
			line[0], line[1], other[0], other[1]
		)
		if near[0].distance_to(near[1]) <= MEETS_ROOM * body.get_size():
			_meet((near[0] + near[1]) * 0.5, target)
			return true
	return false


## The weapon got to [param target] before theirs was there to meet it. Theirs is so close to its
## strike that it catches up now, in the moment where both stand still.
func _meet_early(first: Touch, target: FighterBody) -> void:
	var tick: float = get_physics_process_delta_time()
	body.character.go_back((1.0 - first.share) * tick)
	var clip: ActionClip = target.character.get_action()
	var least: float = INF
	var best_time: float = target.character.get_action_time()
	var place: Vector2 = first.blow.point
	for step: int in MOST_TICKS_AHEAD:
		if target.character.get_action_time() > clip.strike_to:
			break
		var ours: PackedVector2Array = body.character.get_weapon_line()
		var theirs: PackedVector2Array = target.character.get_weapon_line()
		if ours.is_empty() or theirs.is_empty():
			break
		var near: PackedVector2Array = Geometry2D.get_closest_points_between_segments(
			ours[0], ours[1], theirs[0], theirs[1]
		)
		var gap: float = near[0].distance_to(near[1])
		if gap < least:
			least = gap
			best_time = target.character.get_action_time()
			place = (near[0] + near[1]) * 0.5
		if gap <= MEETS_ROOM * body.get_size():
			break
		target.character.go_back(-tick)
	target.character.go_back((target.character.get_action_time() - best_time) / clip.speed)
	_meet(place, target)
	target.character.catch_up()


func _meet(place: Vector2, target: FighterBody) -> void:
	_touched_something = true
	body.end_chase()
	body.clash(target, place)


func _sooner(one: Touch, other: Touch) -> Touch:
	if one == null or (other != null and other.share < one.share):
		return other
	return one


## Returns where the weapon runs into the one of [param target], if they strike too, or null.
func _find_weapon(
	clip: ActionClip, lines: Array[PackedVector2Array], index: int, target: FighterBody, delta: float
) -> Touch:
	var from: PackedVector2Array = _last_lines[index]
	var to: PackedVector2Array = lines[index]
	if not target.is_swinging() or body.rules.attacks.kind_of(clip) == AttackBook.Kind.KICK:
		return null
	var other: PackedVector2Array = target.character.get_weapon_line()
	if other.is_empty():
		return null
	var contact: WeaponContact = WeaponContact.find(
		from, to, other, CLASH_ROOM * target.get_size(), _steps(from, to)
	)
	if contact == null:
		return null
	contact.is_edge = index > 0
	var touch: Touch = _touch_at(contact, clip, from, to, target.get_velocity(), delta)
	touch.blow.on = Blow.On.WEAPON
	touch.blow.zone = BodyZone.Id.NEAR_FOREARM
	return touch


## Returns the first part of [param target] that the line [param index] of the weapon touches in
## this tick, or null. Of parts that lie over each other the front one counts,
## as it is the one that is seen.
func _find_part(
	clip: ActionClip, lines: Array[PackedVector2Array], index: int, target: FighterBody, delta: float
) -> Touch:
	var from: PackedVector2Array = _last_lines[index]
	var to: PackedVector2Array = lines[index]
	var steps: int = _steps(from, to)
	var size: float = target.get_size()
	var aimed: BodyZone = null
	if body.rules.attacks.kind_of(clip) != AttackBook.Kind.KICK:
		# A kick lands on whatever it touches.
		aimed = target.find_zone_at(body.get_aim(), AIM_ROOM)
	var is_swipe: bool = body.rules.attacks.is_swipe(body.character.definition, clip)
	var zones: Array[BodyZone] = []
	var places: Array[PackedVector2Array] = []
	for zone: BodyZone in BodyZone.all():
		var line: PackedVector2Array = target.get_zone_line(zone)
		if not line.is_empty():
			zones.append(zone)
			places.append(line)
	for step: int in range(0, steps + 1):
		var contact: WeaponContact = null
		var front: BodyZone = null
		var blade: PackedVector2Array = between(from, to, float(step) / steps)
		if is_swipe and not _is_level(blade):
			continue
		for place: int in zones.size():
			if front != null and zones[place].depth >= front.depth:
				continue
			var line: PackedVector2Array = places[place]
			var near: PackedVector2Array = Geometry2D.get_closest_points_between_segments(
				blade[0], blade[1], line[0], line[1]
			)
			if near[0].distance_to(near[1]) > (zones[place].radius + HALF_BLADE) * size:
				continue
			front = zones[place]
			contact = WeaponContact.new()
			contact.share = float(step) / steps
			contact.blade = blade
			contact.point = near[0]
			contact.normal = near[1].direction_to(near[0])
		if contact == null or _goes_past(front, aimed, blade, target):
			continue
		contact.is_edge = index > 0
		var touch: Touch = _touch_at(contact, clip, from, to, target.get_velocity(), delta)
		touch.blow.zone = front.id
		if touch.blow.directness() <= 0.0:
			touch.blow.normal = -touch.blow.direction
		return touch
	return null


## A flat swipe comes around from the side of the viewer and only gets to where it is aimed at its
## end, however low it looks before that.
func _is_level(blade: PackedVector2Array) -> bool:
	var way: Vector2 = blade[1] - blade[0]
	return absf(way.angle_to(body.get_aim() - blade[0])) < LEVEL


## Returns whether the weapon goes in front of [param zone] to what it is aimed at. That is so
## for a limb that hangs behind the aimed part, as long as that part is right there.
func _goes_past(
	zone: BodyZone, aimed: BodyZone, blade: PackedVector2Array, target: FighterBody
) -> bool:
	if aimed == null or zone.depth <= aimed.depth:
		return false
	var line: PackedVector2Array = target.get_zone_line(aimed)
	var near: PackedVector2Array = Geometry2D.get_closest_points_between_segments(
		blade[0], blade[1], line[0], line[1]
	)
	var left: float = near[0].distance_to(near[1]) - aimed.radius * target.get_size()
	return left <= RIGHT_THERE * target.get_size()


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
	_measure(touch, clip, from, to, contact, other_speed, delta)
	return touch


## Lets the weapon run into walls and the ground.
func _hit_walls(clip: ActionClip, lines: Array[PackedVector2Array], delta: float) -> void:
	if clip.strikes_with != ActionClip.Striker.WEAPON or clip.moves_shield:
		return
	var space: PhysicsDirectSpaceState2D = body.character.get_world_2d().direct_space_state
	for index: int in lines.size():
		var ray: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
			lines[index][0], lines[index][1], WALL_MASK, _get_fighters()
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
		var is_low: bool = (
			touch.blow.kind == AttackBook.Kind.UNDERHAND
			or body.rules.attacks.is_swipe(body.character.definition, clip)
		)
		var sweeps: bool = is_low and contact.normal.y < -0.7
		if sweeps or touch.blow.speed * touch.blow.directness() < body.rules.stone_speed:
			# An underhand or a flat swipe brushes over the ground.
			continue
		touch.blade = lines[0]
		touch.blow.bounce = body.rules.stone_bounce
		_touched_something = true
		body.end_chase()
		body.show_stone_hit(touch.blow)
		_react(touch)
		return


## Returns the shapes that fighters walk with. They are no walls.
func _get_fighters() -> Array[RID]:
	var shapes: Array[RID] = []
	for node: Node in get_tree().get_nodes_in_group(FighterBody.GROUP):
		var fighter: CollisionObject2D = node.get_parent() as CollisionObject2D
		if fighter != null:
			shapes.append(fighter.get_rid())
	return shapes


func _land(touch: Touch, target: FighterBody) -> void:
	_touched_something = true
	body.end_chase()
	var blow: Blow = touch.blow
	# The weapon stands still where it touched, not where it would be at the end of the tick.
	body.character.go_back((1.0 - touch.share) * get_physics_process_delta_time())
	touch.blade = _get_lines(blow.clip)[0]
	if target.will_block(blow):
		_stop_in_front(touch, target)
	target.take(blow)
	_react(touch)


## Takes the weapon back to just before the body. That is where the guard meets it.
func _stop_in_front(touch: Touch, target: FighterBody) -> void:
	var blow: Blow = touch.blow
	var room: float = target.character.get_guard_gap() * target.get_size()
	var body_line: PackedVector2Array = target.get_zone_line(BodyZone.all()[blow.zone])
	var skin: float = BodyZone.all()[blow.zone].radius * target.get_size()
	for step: int in MOST_STEPS_BACK:
		var best: float = INF
		var lines: Array[PackedVector2Array] = _get_lines(blow.clip)
		for line: PackedVector2Array in lines:
			var near: PackedVector2Array = Geometry2D.get_closest_points_between_segments(
				line[0], line[1], body_line[0], body_line[1]
			)
			if near[0].distance_to(near[1]) < best:
				best = near[0].distance_to(near[1])
				blow.point = near[0]
		touch.blade = lines[0]
		if best >= skin + room * NEAR_ENOUGH or step == MOST_STEPS_BACK - 1:
			break
		body.character.go_back((skin + room - best) / maxf(blow.speed, FAST))
	blow.along = touch.blade[0].direction_to(touch.blade[1])
	blow.on = target.get_guard_side()
	blow.normal = -blow.direction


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
		body.be_parried(blow.defender, strength)
	else:
		body.lose_control(blow.clip, strength, blow.defender if blow.was_guarded else null)
	body.shove += blow.normal.x * blow.push * rules.push_back


func _steps(from: PackedVector2Array, to: PackedVector2Array) -> int:
	var way: float = maxf(from[0].distance_to(to[0]), from[1].distance_to(to[1]))
	return clampi(ceili(way / STEP), 1, MOST_STEPS)


## Works out what the weapon does where it touches.
func _measure(
	touch: Touch,
	clip: ActionClip,
	from: PackedVector2Array,
	to: PackedVector2Array,
	contact: WeaponContact,
	other_speed: Vector2,
	delta: float
) -> void:
	var blow: Blow = touch.blow
	var blade: PackedVector2Array = contact.blade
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
	var is_swipe: bool = rules.attacks.is_swipe(body.character.definition, clip)
	var drawn: DrawnBlow = rules.attacks.find_drawn(clip)
	# A drawn blow is as strong wherever in the swing it lands. Or an answer from up close is too weak.
	var speed_share: float = rules.speed_share(blow.speed) if drawn == null else 1.0
	if is_swipe and drawn == null:
		# A wide swing gets faster than a stab can, but it is not meant to hit harder.
		speed_share = minf(speed_share, 1.0)
		speed_share *= rules.attacks.find_set(body.character.definition).swipe_power
	var power: float = speed_share * rules.kind_damage[blow.kind]
	var known: AttackSet = rules.attacks.find_set(body.character.definition)
	if known != null and blow.kind != AttackBook.Kind.KICK:
		power *= known.power
	if drawn != null:
		power *= drawn.power
	# An edge cuts across its length. A point stabs along it.
	var along: float = maxf(blow.direction.dot(axis), 0.0)
	var is_stab: bool = along > 0.7 and share > 0.5 and not is_swipe
	var across: float = SWIPE_CUT if is_swipe else absf(blow.direction.cross(axis))
	if drawn != null:
		# It does the same every time.
		is_stab = drawn.stabs
		along = 1.0
		across = 1.0
	blow.stab = weapon.stab * power * along if is_stab else 0.0
	blow.cut = 0.0 if is_stab else weapon.cut * power * across
	blow.blunt = weapon.blunt * power
	if drawn == null and not contact.is_edge and share < _sharp_from(clip):
		blow.stab *= rules.haft_damage
		blow.cut *= rules.haft_damage
		blow.blunt *= rules.haft_damage
	blow.knockback = weapon.knockback
	if AttackBook.is_heavy(blow.kind):
		blow.knockback *= rules.heavy_knockback
	elif is_stab:
		blow.knockback *= rules.stab_knockback
	blow.push = minf(
		rules.push * weapon.weight * rules.speed_share(blow.speed) * rules.kind_push[blow.kind],
		rules.strongest_push
	)
	var to_rig: Transform2D = body.character.get_rig_root().global_transform.affine_inverse()
	touch.blade = blade
	touch.grip_speed = to_rig.basis_xform(to[0] - from[0]) / delta
	touch.turning = (
		angle_difference(WeaponRecoil.angle_of(to_rig * from), WeaponRecoil.angle_of(to_rig * to))
		/ delta
	)


## Returns from which share of its length on the weapon hurts as much as it can.
func _sharp_from(clip: ActionClip) -> float:
	if clip.strikes_with != ActionClip.Striker.WEAPON or clip.moves_shield:
		return 0.0
	var known: AttackSet = body.rules.attacks.find_set(body.character.definition)
	return known.sharp_from if known != null else 0.0


## Returns the weapon at [param share] of its way. It turns, so its tip goes along an arc.
## One that comes past the viewer to the other side goes straight.
static func between(
	from: PackedVector2Array, to: PackedVector2Array, share: float
) -> PackedVector2Array:
	var grip: Vector2 = from[0].lerp(to[0], share)
	var old: Vector2 = from[1] - from[0]
	var new: Vector2 = to[1] - to[0]
	if absf(old.angle_to(new)) > TURNED_OVER:
		return PackedVector2Array([grip, from[1].lerp(to[1], share)])
	var angle: float = lerp_angle(old.angle(), new.angle(), share)
	var length: float = lerpf(old.length(), new.length(), share)
	return PackedVector2Array([grip, grip + Vector2.from_angle(angle) * length])
