class_name BlowFinder
extends Node
## Finds out what the blows of a fighter hit, and hands them to the [FighterBody] they hit.
##
## Put it beside the [FighterBody]. It follows the weapon through everything it passed since
## the last tick. Of the body parts it touches, the one nearest to the line of aim takes the
## blow. The damage comes from how fast the weapon went right there: near the tip of a swing
## a lot, near the grip little. It needs no physics shapes, only where the bones are.

## The weapon goes no further than this, in pixels, in one piece of its way.
const STEP: float = 7.0
const MOST_STEPS: int = 14
## Places looked at along each body part.
const SAMPLES: int = 5
## Half the thickness of a weapon, in character pixels.
const HALF_BLADE: float = 2.5
## A touch this near to the line of aim is taken at once. Otherwise the blow waits a tick for
## a better one.
const GOOD_AIM: float = 3.0
## Height of the shoulders, where the line of aim starts, in leg lengths.
const SHOULDERS: float = 1.5
## Bodies further away than this are left out, in leg lengths from the attacker.
const REACH: float = 5.0

@export var body: FighterBody

var _hit: Array[int] = []
var _last_lines: Array[PackedVector2Array] = []
var _last_time: float = 0.0
## The best touch so far of each body that is being hit.
var _touches: Dictionary[FighterBody, Touch] = {}


class Touch:
	extends RefCounted
	var blow: Blow
	## Distance from the line of aim.
	var miss: float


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
	var lines: Array[PackedVector2Array] = body.character.get_striking_lines()
	if clip.is_striking(_last_time, time) and body.can_strike(clip):
		if time > _last_time and _last_lines.size() == lines.size():
			_sweep(clip, lines, delta)
	else:
		_land_all()
	_last_lines = lines
	_last_time = time


func _start_over() -> void:
	_land_all()
	_hit.clear()
	_last_lines.clear()
	_last_time = 0.0


func _land_all() -> void:
	for target: FighterBody in _touches:
		if is_instance_valid(target):
			target.take(_touches[target].blow)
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
		if found != null and (before == null or found.miss < before.miss - 0.5):
			_touches[target] = found
			if found.miss > GOOD_AIM:
				continue
		elif before == null:
			continue
		_hit.append(target.get_instance_id())
		var landed: Blow = _touches[target].blow
		_touches.erase(target)
		target.take(landed)


func _nearer(one: Touch, other: Touch) -> Touch:
	if one == null or (other != null and other.miss < one.miss):
		return other
	return one


## Returns the best touch of [param target] while the weapon goes from [param from] to
## [param to], or null.
func _touch(
	clip: ActionClip,
	from: PackedVector2Array,
	to: PackedVector2Array,
	target: FighterBody,
	delta: float
) -> Touch:
	var way: float = maxf(from[0].distance_to(to[0]), from[1].distance_to(to[1]))
	var steps: int = clampi(ceili(way / STEP), 1, MOST_STEPS)
	var size: float = target.get_size()
	var eye: Vector2 = _shoulder()
	var aim: Vector2 = _aim_from(eye)
	var best: Touch = null
	var best_line: PackedVector2Array = []
	for zone: BodyZone in BodyZone.all():
		var line: PackedVector2Array = target.get_zone_line(zone)
		if line.is_empty():
			continue
		var room: float = (zone.radius + HALF_BLADE) * size
		for sample: int in SAMPLES:
			var place: Vector2 = line[0].lerp(line[1], float(sample) / (SAMPLES - 1))
			var along: float = maxf((place - eye).dot(aim), 0.0)
			var miss: float = place.distance_to(eye + aim * along) / size + zone.depth
			if best != null and miss >= best.miss:
				continue
			for step: int in range(1, steps + 1):
				var blade: PackedVector2Array = between(from, to, float(step) / steps)
				var near: Vector2 = Geometry2D.get_closest_point_to_segment(
					place, blade[0], blade[1]
				)
				if near.distance_to(place) > room:
					continue
				best = Touch.new()
				best.miss = miss
				best.blow = Blow.new()
				best.blow.zone = zone.id
				best.blow.point = place
				best_line = blade
				break
	if best != null:
		_measure(best.blow, clip, from, to, best_line, target, delta)
	return best


## Works out what the weapon does where it touches.
func _measure(
	blow: Blow,
	clip: ActionClip,
	from: PackedVector2Array,
	to: PackedVector2Array,
	blade: PackedVector2Array,
	target: FighterBody,
	delta: float
) -> void:
	var axis: Vector2 = blade[0].direction_to(blade[1])
	var length: float = maxf(blade[0].distance_to(blade[1]), 0.001)
	var share: float = clampf((blow.point - blade[0]).dot(axis) / length, 0.0, 1.0)
	var velocity: Vector2 = to[0].lerp(to[1], share) - from[0].lerp(from[1], share)
	velocity = velocity / delta - target.get_velocity()
	var rules: CombatRules = body.rules
	var weapon: WeaponDamage = rules.damage_of(body.character.definition, clip)
	blow.attacker = body
	blow.clip = clip
	blow.speed = velocity.length()
	blow.direction = velocity.normalized() if velocity != Vector2.ZERO else axis
	var power: float = rules.speed_share(blow.speed)
	# An edge cuts across its length. A point stabs along it.
	var along: float = maxf(blow.direction.dot(axis), 0.0)
	var is_stab: bool = along > 0.7 and share > 0.5
	blow.stab = weapon.stab * power * along if is_stab else 0.0
	blow.cut = 0.0 if is_stab else weapon.cut * power * absf(blow.direction.cross(axis))
	blow.blunt = weapon.blunt * power
	blow.push = rules.push * weapon.weight * power
	# The mark is on the side the weapon came from.
	var zone: BodyZone = BodyZone.all()[blow.zone]
	blow.point -= blow.direction * zone.radius * 0.35 * target.get_size()


func _shoulder() -> Vector2:
	var unit: float = body.character.get_leg_length() * body.get_size()
	return body.character.global_position + Vector2(0.0, -SHOULDERS * unit)


func _aim_from(eye: Vector2) -> Vector2:
	var motion: MotionInput = body.character.motion
	if motion.has_look_target and motion.look_target != eye:
		return eye.direction_to(motion.look_target)
	return Vector2(body.character.get_facing(), 0.0)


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
