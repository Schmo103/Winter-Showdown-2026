class_name SpiritWolf
extends Node2D
## The wolf that the finisher "Spirit wolf" calls: it rises out of the snow, howls, runs, leaps at the opponent's
## throat, drags them down, shakes them and flings them away.
##
## It is drawn in six pieces ([code]pieces/wolf_*.tres[/code]), and each of them bends along its bones, so that
## there are no seams at the joints. Its poses are in [member _keys], in the time of the finisher. In between it
## runs, and each paw stays where it was put down. All lengths are in the pixels of the drawing, with the ground
## at 0 and the wolf looking to the right.

## Emitted when a paw comes down on the ground, with where that is in world space.
signal stepped(place: Vector2)

## The numbers of a pose. Angles are in degrees and how much a piece is turned from how it is drawn, whatever
## the others do. Each paw has a place, seen from where it is drawn, and an angle.
enum Is {
	X, Y, HIPS, LOIN, CHEST, NECK, HEAD, JAW, TAIL, CURL, PLANTED,
	NEAR_FORE, FAR_FORE = NEAR_FORE + 3, NEAR_HIND = FAR_FORE + 3, FAR_HIND = NEAR_HIND + 3, COUNT = FAR_HIND + 3,
}

const SHADER: Shader = preload("res://combat/finishers/spirit_wolf.gdshader")
## Size of the squares that the pieces are cut into to bend them.
const CELL: float = 9.0
## How far around a joint the two pieces beside it share the bending.
const BLEND: float = 7.0
## The bones of each piece, from joint to joint, as it is drawn.
static var _bones: Dictionary[String, PackedVector2Array] = {
	"wolf_body": PackedVector2Array([Vector2(-38, -55), Vector2(-12, -56), Vector2(16, -57), Vector2(34, -64), Vector2(54, -79)]),
	"wolf_tail": PackedVector2Array([Vector2(0, 0), Vector2(-16, 0), Vector2(-32, 0), Vector2(-52, 0)]),
	"wolf_fore": PackedVector2Array([Vector2(0, 0), Vector2(-3.5, 15), Vector2(0, 33), Vector2(1.6, 43.4), Vector2(9.6, 44.4)]),
	"wolf_hind": PackedVector2Array([Vector2(0, 0), Vector2(6, 14), Vector2(-5.5, 31), Vector2(-2.6, 47.4), Vector2(5.4, 48.4)]),
}
const MIDDLE: Vector2 = Vector2(2.0, -56.5)
const TAIL_AT: Vector2 = Vector2(-37.0, -56.0)
const HEAD_AT: Vector2 = Vector2(50.0, -77.0)
const JAW_HINGE: Vector2 = Vector2(5.0, 4.0)
## Seen from where the head begins.
const BITES_WITH: Vector2 = Vector2(24.0, 5.0)
const EYE: Vector2 = Vector2(12.0, -4.6)
## Where the legs begin on the body, the near one and the far one.
static var _fore_at: PackedVector2Array = PackedVector2Array([Vector2(24.0, -46.0), Vector2(30.0, -47.0)])
static var _hind_at: PackedVector2Array = PackedVector2Array([Vector2(-29.0, -50.0), Vector2(-23.0, -51.0)])
const FAR_LIGHT: float = 0.5
## Down to here the top of a leg goes over into the fur of the body.
const LEG_FADES: Vector2 = Vector2(-9.0, 7.0)

## How far it gets with one bound.
const STRIDE: float = 118.0
## When each leg comes down in a bound, and for what share of it a paw is on the ground.
const FOOTFALLS: Dictionary[int, float] = {
	Is.FAR_HIND: 0.0, Is.NEAR_HIND: 0.09, Is.FAR_FORE: 0.45, Is.NEAR_FORE: 0.56,
}
const ON_GROUND: float = 0.2
## Where a paw is in the rest of a bound: when, x, y and its angle.
static var _swing: Array[PackedFloat32Array] = [
	PackedFloat32Array([0.2, -12.0, 0.0, 10.0]),
	PackedFloat32Array([0.32, -42.0, -12.0, 80.0]),
	PackedFloat32Array([0.48, -20.0, -25.0, 95.0]),
	PackedFloat32Array([0.66, 14.0, -26.0, 55.0]),
	PackedFloat32Array([0.84, 40.0, -14.0, -12.0]),
	PackedFloat32Array([1.0, 12.0, 0.0, -4.0]),
]

## Its poses: when, and the numbers of [enum Is].
static var _keys: Array[PackedFloat32Array] = [
	# Low in the snow.
	PackedFloat32Array([0.35, -6, 24, -8, -4, 6, 34, 26, 0, -30, -10, 1, 10, 0, 0, 4, 0, 0, 8, 0, 0, 2, 0, 0]),
	PackedFloat32Array([0.55, -4, 12, -8, -6, -4, 8, 0, 4, -20, -10, 1, 6, 0, 0, 0, 0, 0, 6, 0, 0, 0, 0, 0]),
	# It howls.
	PackedFloat32Array([0.70, -3, 1, -6, -8, -12, -30, -52, 20, -26, 14, 1, 4, 0, 0, -4, 0, 0, 4, 0, 0, -4, 0, 0]),
	PackedFloat32Array([0.86, -3, 0, -6, -8, -13, -34, -60, 27, -22, 20, 1, 4, 0, 0, -4, 0, 0, 4, 0, 0, -4, 0, 0]),
	# Coiled.
	PackedFloat32Array([0.97, -12, 15, -16, -2, 12, 30, 12, 8, 6, 8, 1, 6, 0, 0, 0, 0, 0, 10, 0, 0, 4, 0, 0]),
	# The leap, all of it stretched.
	PackedFloat32Array([1.38, 0, -6, 4, -10, -16, -16, -4, 34, 4, -8, 0, 34, -20, -30, 40, -14, -30, -34, -2, 60, -28, -4, 60]),
	PackedFloat32Array([1.50, 0, -4, 2, -10, -16, -14, -10, 40, 10, -8, 0, 44, -30, -40, 38, -22, -40, -40, -12, 80, -34, -12, 80]),
	# It has them by the throat, and its weight takes them down.
	PackedFloat32Array([1.56, 0, 0, -6, -12, -14, 0, 4, 8, 16, 0, 0, 38, -26, -30, 30, -16, -30, -30, -10, 70, -24, -12, 70]),
	PackedFloat32Array([1.74, 0, 0, -14, -10, -4, 18, 18, 6, 26, 10, 0, 34, -20, -10, 28, -12, -10, -4, -12, 40, 8, -14, 40]),
	PackedFloat32Array([1.92, -4, 8, -12, 8, 24, 74, 54, 8, 20, 16, 1, 16, 0, 0, 26, 0, 0, 6, 0, 0, 12, 0, 0]),
	PackedFloat32Array([2.44, -10, 10, -14, 8, 24, 76, 56, 6, 12, 16, 1, 14, 0, 0, 26, 0, 0, 2, 0, 0, 10, 0, 0]),
	# Up and away with them.
	PackedFloat32Array([2.60, 2, -2, 2, -8, -18, -16, -22, 14, -12, -10, 1, 10, 0, 0, 15, 0, 0, 4, 0, 0, 10, 0, 0]),
	PackedFloat32Array([2.70, 4, -2, 2, -8, -18, -22, -30, 32, -16, -12, 1, 10, 0, 0, 15, 0, 0, 4, 0, 0, 10, 0, 0]),
	PackedFloat32Array([2.98, 0, 0, 0, -2, -4, -6, -6, 12, -6, 6, 1, 10, 0, 0, 13, 0, 0, 4, 0, 0, 8, 0, 0]),
	PackedFloat32Array([3.40, 0, 0, 0, -2, -4, -8, -10, 6, -10, 14, 1, 10, 0, 0, 13, 0, 0, 4, 0, 0, 8, 0, 0]),
]
## It runs from here to there, and how long it takes to get into it and out of it.
const RUNS: Vector2 = Vector2(0.97, 1.38)
const RUN_BLENDS: float = 0.07
## Where in a bound it starts to run: the hind legs push it off.
const RUN_STARTS: float = 0.16
## Where it rises, and how far it runs, in pixels ahead of the attacker.
const LAIR: float = -66.0
const LEAPS_FROM: float = 44.0
## When it has them, and when it lets go of them again.
const BITES_AT: float = 1.55
const LETS_GO_AT: float = 2.6
## Where it brings their neck after that: when, how far ahead, and how high above the ground.
static var _drags: Array[Vector3] = [
	Vector3(1.55, 0.0, 80.0), Vector3(1.72, 24.0, 76.0), Vector3(1.92, 56.0, 13.0), Vector3(2.44, 62.0, 12.0),
	Vector3(2.6, 70.0, 74.0),
]
## It runs in front of everyone from here on.
const COMES_AROUND: float = 1.2
const LEAVES_FOR: float = 0.3
const APPEARS: Vector2 = Vector2(0.36, 0.72)
const VANISHES: Vector2 = Vector2(2.86, 3.28)
const SHAKES: Vector2 = Vector2(1.98, 2.44)
## How often it shakes them per second, and how far in degrees.
const SHAKE_RATE: float = 5.6
const SHAKE: float = 15.0
## How many of its last places the light of its eye is drawn along.
const EYE_TRAIL: int = 9
const GLOWS: Vector2 = Vector2(1.08, 1.7)
const EYE_COLOR: Color = Color(0.72, 0.93, 1.0)
const INK: Color = Color(0.03, 0.05, 0.09)


## A piece, cut into squares. All of it that does not change is worked out once.
class Piece:
	extends RefCounted
	var texture: Texture2D
	var points: PackedVector2Array
	var uvs: PackedVector2Array
	var indices: PackedInt32Array
	## Which bone each corner belongs to, and how much of it follows the next one or the one before.
	var bone: PackedInt32Array
	var other: PackedInt32Array
	var share: PackedFloat32Array
	## The rest pose, turned back.
	var undone: Array[Transform2D]


static var _pieces: Dictionary[String, Piece] = {}

var time: float = 0.0
## Where it stands, in world space.
var place: Vector2
var side: float = 1.0
var unit: float = 1.0

var _pose: PackedFloat32Array
var _run: float = 0.0
## Return where a place of the finisher is, see [method FinisherPlay.find_place].
var _find: Callable
var _bite: Vector2
var _sprang_from: Vector2
var _speed: Vector2
var _ground: float = 0.0
## When it was sent away, or below 0.
var _left_at: float = -1.0
var _head: Transform2D
var _joints: PackedVector2Array
var _eyes: PackedVector2Array
var _down: Dictionary[int, bool] = {}
var _glow: Node2D = Node2D.new()


func _init() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var look: ShaderMaterial = ShaderMaterial.new()
	look.shader = SHADER
	material = look
	_glow.show_behind_parent = true
	_glow.draw.connect(_draw_glow)
	add_child(_glow)


## Lets it begin at [param from] seconds of the finisher. [param find] returns where a place of that is.
func begin(from: float, find: Callable) -> void:
	time = from
	_find = find
	place = find.call(Vector2(LAIR, 0.0))
	update_pose()


## Moves it on by [param delta] seconds of the finisher. [param has_them] tells whether its teeth are in someone.
func step(delta: float, has_them: bool) -> void:
	time += delta
	var before: Vector2 = place
	if _left_at >= 0.0:
		place += _speed * delta
	elif time < RUNS.y:
		var share: float = clampf(inverse_lerp(RUNS.x, RUNS.y, time), 0.0, 1.0)
		# It needs a moment to get going.
		share = lerpf(share * share, share, 0.6)
		place = _find.call(Vector2(lerpf(LAIR, LEAPS_FROM, share), 0.0))
		_sprang_from = place
	if time > RUNS.x and time < RUNS.y:
		_run += absf(place.x - before.x) / (STRIDE * unit)
	update_pose()
	if _left_at < 0.0 and time >= RUNS.y:
		_leap(has_them)
	if delta > 0.0 and _left_at < 0.0:
		_speed = (place - before) / delta


## Sends it away: it fades while it goes on.
func leave() -> void:
	if _left_at < 0.0:
		_left_at = time


## Brings its mouth to where it has to be by now.
func _leap(has_them: bool) -> void:
	var mouth: Vector2 = get_mouth() - place
	if time < BITES_AT or time > _drags[2].x and time < SHAKES.y:
		# Later they are not on the ground.
		_ground = _find.call("v").y
	if time < BITES_AT:
		_bite = _find.call("v.neck")
		var share: float = inverse_lerp(RUNS.y, BITES_AT, time)
		place = _sprang_from.lerp(_bite - mouth, share)
		place.y -= sin(share * PI) * 7.0 * unit
		return
	var goal: Vector2 = _find_drag()
	var neck: Vector2 = Vector2(_bite.x + goal.x * side * unit, _ground - goal.y * unit)
	if time < _drags[1].x:
		neck.y = lerpf(_bite.y, neck.y, inverse_lerp(BITES_AT, _drags[1].x, time))
	if time < LETS_GO_AT or not has_them:
		place.x = neck.x - mouth.x
	# In the end it stands on its own feet.
	var stands: float = smoothstep(_drags[1].x, _drags[2].x, time)
	place.y = lerpf(neck.y - mouth.y, _ground, stands)


func _find_drag() -> Vector2:
	var next: int = 1
	while next < _drags.size() - 1 and _drags[next].x < time:
		next += 1
	var from: Vector3 = _drags[next - 1]
	var to: Vector3 = _drags[next]
	var share: float = clampf(inverse_lerp(from.x, to.x, time), 0.0, 1.0)
	return Vector2(lerpf(from.y, to.y, share), lerpf(from.z, to.z, share))


## Works out its pose, and with that where its mouth is.
func update_pose() -> void:
	_pose = _find_pose()
	position = place
	scale = Vector2(side, 1.0) * unit
	_joints = _bend_body()
	var neck: Transform2D = _between(_bones["wolf_body"], _joints, 3)
	_head = Transform2D(deg_to_rad(_pose[Is.HEAD]), neck * HEAD_AT)


## Draws it as it is now. Call this once per tick, after it has been put where it belongs.
func show_pose() -> void:
	position = place
	z_index = FinisherPlay.FRONT if time >= COMES_AROUND else FinisherPlay.BACK
	_eyes.append(transform * (_head * EYE))
	if _eyes.size() > EYE_TRAIL:
		_eyes.remove_at(0)
	_tell_steps()
	queue_redraw()
	_glow.queue_redraw()


## Returns where its teeth meet, in world space.
func get_mouth() -> Vector2:
	return Transform2D(0.0, scale, 0.0, place) * (_head * BITES_WITH)


## Returns a place on its back, from the tail at 0 to the head at 1, in world space.
func get_back(share: float) -> Vector2:
	var at: float = share * (_joints.size() - 1)
	var index: int = mini(int(at), _joints.size() - 2)
	return transform * (_joints[index].lerp(_joints[index + 1], at - index) + Vector2(0.0, -6.0))


func is_over() -> bool:
	return time >= VANISHES.y or _left_at >= 0.0 and time >= _left_at + LEAVES_FOR


# ---- Poses

func _find_pose() -> PackedFloat32Array:
	var pose: PackedFloat32Array = _find_key_pose()
	var runs: float = smoothstep(RUNS.x - 0.02, RUNS.x + RUN_BLENDS, time)
	runs *= 1.0 - smoothstep(RUNS.y - RUN_BLENDS, RUNS.y + 0.04, time)
	if runs > 0.0:
		var bound: PackedFloat32Array = _find_bound(fposmod(RUN_STARTS + _run, 1.0))
		for index: int in Is.COUNT:
			pose[index] = lerpf(pose[index], bound[index], runs)
	var shakes: float = smoothstep(SHAKES.x, SHAKES.x + 0.08, time)
	shakes *= 1.0 - smoothstep(SHAKES.y - 0.06, SHAKES.y, time)
	if shakes > 0.0:
		var turn: float = (time - SHAKES.x) * SHAKE_RATE * TAU
		pose[Is.HEAD] += sin(turn) * SHAKE * shakes
		pose[Is.NECK] += sin(turn + 0.7) * SHAKE * 0.7 * shakes
		pose[Is.CHEST] += sin(turn + 1.3) * SHAKE * 0.25 * shakes
		pose[Is.X] += sin(turn + 0.7) * 5.0 * shakes
		pose[Is.TAIL] -= sin(turn) * SHAKE * shakes
	return pose


## Goes smoothly from key to key, without stopping at each.
func _find_key_pose() -> PackedFloat32Array:
	var next: int = 1
	while next < _keys.size() - 1 and _keys[next][0] < time:
		next += 1
	var from: PackedFloat32Array = _keys[next - 1]
	var to: PackedFloat32Array = _keys[next]
	var before: PackedFloat32Array = _keys[maxi(next - 2, 0)]
	var after: PackedFloat32Array = _keys[mini(next + 1, _keys.size() - 1)]
	var span: float = to[0] - from[0]
	var share: float = clampf((time - from[0]) / span, 0.0, 1.0)
	var pose: PackedFloat32Array = PackedFloat32Array()
	pose.resize(Is.COUNT)
	for index: int in Is.COUNT:
		var a: float = from[index + 1]
		var b: float = to[index + 1]
		var leaves: float = 0.0
		var comes: float = 0.0
		# A number that turns back at a key has no speed there.
		if (a - before[index + 1]) * (b - a) > 0.0:
			leaves = (b - before[index + 1]) / (to[0] - before[0]) * span
		if (b - a) * (after[index + 1] - b) > 0.0:
			comes = (after[index + 1] - a) / (after[0] - from[0]) * span
		var most: float = absf(b - a) * 3.0
		pose[index] = _curve(a, b, clampf(leaves, -most, most), clampf(comes, -most, most), share)
	return pose


static func _curve(from: float, to: float, leaves: float, comes: float, share: float) -> float:
	var two: float = share * share
	var three: float = two * share
	return (
		(2.0 * three - 3.0 * two + 1.0) * from + (three - 2.0 * two + share) * leaves
		+ (3.0 * two - 2.0 * three) * to + (three - two) * comes
	)


## Returns the pose at [param share] of a bound: the hind legs push off, it flies stretched, lands on the fore
## legs, and gathers itself.
func _find_bound(share: float) -> PackedFloat32Array:
	var pose: PackedFloat32Array = PackedFloat32Array()
	pose.resize(Is.COUNT)
	var stretched: float = cos((share - 0.36) * TAU)
	var rocks: float = sin((share - 0.36) * TAU)
	pose[Is.Y] = 4.0 - 7.0 * absf(stretched)
	pose[Is.HIPS] = -10.0 + 18.0 * stretched + 4.0 * rocks
	pose[Is.LOIN] = -4.0 * stretched + 6.0 * rocks
	pose[Is.CHEST] = 5.0 - 14.0 * stretched + 6.0 * rocks
	pose[Is.NECK] = 20.0 - 9.0 * stretched
	pose[Is.HEAD] = 9.0 - 4.0 * rocks
	pose[Is.JAW] = 13.0 + 5.0 * stretched
	pose[Is.TAIL] = 8.0 - 12.0 * rocks
	pose[Is.CURL] = 9.0 * stretched
	pose[Is.PLANTED] = 1.0
	for leg: int in FOOTFALLS:
		var at: float = fposmod(share - FOOTFALLS[leg], 1.0)
		var paw: Vector3 = Vector3(lerpf(12.0, -12.0, at / ON_GROUND), 0.0, 0.0)
		if at >= ON_GROUND:
			paw = _find_swing(at)
		pose[leg] = paw.x + (12.0 if leg >= Is.NEAR_HIND else 0.0)
		pose[leg + 1] = paw.y
		pose[leg + 2] = paw.z
	return pose


func _find_swing(at: float) -> Vector3:
	var next: int = 1
	while next < _swing.size() - 1 and _swing[next][0] < at:
		next += 1
	var from: PackedFloat32Array = _swing[next - 1]
	var to: PackedFloat32Array = _swing[next]
	var share: float = (at - from[0]) / (to[0] - from[0])
	var before: PackedFloat32Array = _swing[maxi(next - 2, 0)]
	var after: PackedFloat32Array = _swing[mini(next + 1, _swing.size() - 1)]
	var found: Vector3 = Vector3.ZERO
	for index: int in 3:
		found[index] = cubic_interpolate(
			from[index + 1], to[index + 1], before[index + 1], after[index + 1], share
		)
	found.y = minf(found.y, 0.0)
	return found


## Returns the joints of the body: from its middle to the back, and to the front.
func _bend_body() -> PackedVector2Array:
	var drawn: PackedVector2Array = _bones["wolf_body"]
	var joints: PackedVector2Array = drawn.duplicate()
	var middle: Vector2 = MIDDLE + Vector2(_pose[Is.X], _pose[Is.Y])
	var loin: float = deg_to_rad(_pose[Is.LOIN])
	joints[1] = middle + (drawn[1] - MIDDLE).rotated(loin)
	joints[2] = middle + (drawn[2] - MIDDLE).rotated(loin)
	joints[0] = joints[1] + (drawn[0] - drawn[1]).rotated(deg_to_rad(_pose[Is.HIPS]))
	joints[3] = joints[2] + (drawn[3] - drawn[2]).rotated(deg_to_rad(_pose[Is.CHEST]))
	joints[4] = joints[3] + (drawn[4] - drawn[3]).rotated(deg_to_rad(_pose[Is.NECK]))
	return joints


func _bend_tail(from: Vector2) -> PackedVector2Array:
	var joints: PackedVector2Array = [from]
	var drawn: PackedVector2Array = _bones["wolf_tail"]
	for index: int in drawn.size() - 1:
		# It never hangs still, and each piece comes after the one before.
		var waves: float = sin(time * 11.0 - index * 1.1) * 5.0 * (index + 1)
		var angle: float = deg_to_rad(_pose[Is.TAIL] + _pose[Is.CURL] * index + waves)
		joints.append(joints[index] + (drawn[index + 1] - drawn[index]).rotated(angle))
	return joints


## Returns the joints of a leg that begins at [param from], so that its paw is where the pose wants it. A leg
## that is too short for that points there.
func _bend_leg(
	drawn: PackedVector2Array, from: Vector2, stands: Vector2, leg: int, knee: float
) -> PackedVector2Array:
	var paw: Vector2 = stands + drawn[3] + Vector2(_pose[leg], _pose[leg + 1])
	paw += Vector2(_pose[Is.X], _pose[Is.Y]) * (1.0 - _pose[Is.PLANTED])
	var angle: float = deg_to_rad(_pose[leg + 2])
	var ankle: Vector2 = paw - (drawn[3] - drawn[2]).rotated(angle)
	var upper: float = drawn[0].distance_to(drawn[1])
	var lower: float = drawn[1].distance_to(drawn[2])
	var far: float = clampf(from.distance_to(ankle), absf(upper - lower) + 1.0, upper + lower - 0.3)
	var way: Vector2 = from.direction_to(ankle)
	ankle = from + way * far
	var along: float = (upper * upper - lower * lower + far * far) / (2.0 * far)
	var beside: float = sqrt(maxf(upper * upper - along * along, 0.0))
	var joints: PackedVector2Array = [from, from + way * along + way.orthogonal() * beside * knee, ankle]
	joints.append(ankle + (drawn[3] - drawn[2]).rotated(angle))
	joints.append(joints[3] + (drawn[4] - drawn[3]).rotated(angle * 0.7))
	return joints


func _tell_steps() -> void:
	for leg: int in FOOTFALLS:
		var is_down: bool = _pose[leg + 1] > -1.0 and _pose[Is.PLANTED] > 0.9
		if is_down and not _down.get(leg, true):
			var hind: bool = leg >= Is.NEAR_HIND
			var x: float = (_hind_at[0].x if hind else _fore_at[0].x) + _pose[leg]
			stepped.emit(transform * Vector2(x, 0.0))
		_down[leg] = is_down


# ---- Drawing

func _draw() -> void:
	if _pose.is_empty():
		return
	var chest: Transform2D = _between(_bones["wolf_body"], _joints, 2)
	var hips: Transform2D = _between(_bones["wolf_body"], _joints, 0)
	var fore: PackedVector2Array = _bones["wolf_fore"]
	var hind: PackedVector2Array = _bones["wolf_hind"]
	_draw_piece("wolf_hind", _bend_leg(hind, hips * _hind_at[1], _hind_at[1], Is.FAR_HIND, 1.0), FAR_LIGHT)
	_draw_piece("wolf_fore", _bend_leg(fore, chest * _fore_at[1], _fore_at[1], Is.FAR_FORE, -1.0), FAR_LIGHT)
	_draw_piece("wolf_tail", _bend_tail(hips * TAIL_AT))
	_draw_piece("wolf_body", _joints)
	_draw_piece("wolf_hind", _bend_leg(hind, hips * _hind_at[0], _hind_at[0], Is.NEAR_HIND, 1.0), 1.0, true)
	_draw_piece("wolf_fore", _bend_leg(fore, chest * _fore_at[0], _fore_at[0], Is.NEAR_FORE, -1.0), 1.0, true)
	var jaw: Transform2D = _head * Transform2D(0.0, JAW_HINGE)
	jaw *= Transform2D(deg_to_rad(_pose[Is.JAW]), Vector2.ZERO) * Transform2D(0.0, -JAW_HINGE)
	_draw_stiff("wolf_jaw", jaw)
	_draw_stiff("wolf_head", _head)


func _draw_piece(
	name_of: String, joints: PackedVector2Array, light: float = 1.0, fades: bool = false
) -> void:
	var piece: Piece = _find_piece(name_of)
	var turns: Array[Transform2D] = []
	for index: int in joints.size() - 1:
		turns.append(_bone(joints, index) * piece.undone[index])
	var points: PackedVector2Array = PackedVector2Array()
	var colors: PackedColorArray = PackedColorArray()
	points.resize(piece.points.size())
	colors.resize(piece.points.size())
	for index: int in piece.points.size():
		var drawn: Vector2 = piece.points[index]
		var point: Vector2 = turns[piece.bone[index]] * drawn
		var share: float = piece.share[index]
		if share > 0.0:
			point = point.lerp(turns[piece.other[index]] * drawn, share)
		points[index] = point
		var solid: float = smoothstep(LEG_FADES.x, LEG_FADES.y, drawn.y) if fades else 1.0
		colors[index] = Color(light, solid, 0.0, _find_presence(point))
	RenderingServer.canvas_item_add_triangle_array(
		get_canvas_item(), piece.indices, points, colors, piece.uvs,
		PackedInt32Array(), PackedFloat32Array(), piece.texture.get_rid()
	)


func _draw_stiff(name_of: String, turn: Transform2D) -> void:
	draw_set_transform_matrix(turn)
	draw_texture_rect(
		FinisherArt.find(name_of), FinisherArt.THINGS[name_of], false,
		Color(1.0, 1.0, 0.0, _find_presence(turn.origin))
	)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## Returns how much of it is there at [param point]. It comes out of the snow head first, and the wind takes it
## from the tail on.
func _find_presence(point: Vector2) -> float:
	var ahead: float = clampf(inverse_lerp(-95.0, 75.0, point.x), 0.0, 1.0)
	if _left_at >= 0.0:
		return clampf(1.0 - (time - _left_at) / LEAVES_FOR * 1.6 + ahead * 0.6, 0.0, 1.0)
	if time < APPEARS.y + 0.1:
		var shown: float = inverse_lerp(APPEARS.x, APPEARS.y, time)
		return clampf(shown * 2.0 - (1.0 - ahead), 0.0, 1.0)
	if time > VANISHES.x:
		var gone: float = inverse_lerp(VANISHES.x, VANISHES.y, time)
		return clampf(1.0 - gone * 2.0 + ahead, 0.0, 1.0)
	return 1.0


## The light of its eye stays behind for a moment.
func _draw_glow() -> void:
	if time < GLOWS.x or time > GLOWS.y or _eyes.size() < 3 or _find_presence(_head.origin) < 0.9:
		return
	var back: Transform2D = transform.affine_inverse()
	for layer: int in 2:
		var above: PackedVector2Array = PackedVector2Array()
		var below: PackedVector2Array = PackedVector2Array()
		for index: int in _eyes.size():
			var way: Vector2 = _eyes[maxi(index - 1, 0)].direction_to(_eyes[mini(index + 1, _eyes.size() - 1)])
			var wide: float = (2.6 if layer == 0 else 1.5) * index / _eyes.size()
			above.append(back * _eyes[index] + way.orthogonal() * wide)
			below.append(back * _eyes[index] - way.orthogonal() * wide)
		for index: int in range(1, above.size()):
			if above[index - 1].distance_to(above[index]) < 1.0:
				continue
			_glow.draw_primitive(
				PackedVector2Array([above[index - 1], above[index], below[index], below[index - 1]]),
				_repeat(INK if layer == 0 else EYE_COLOR), PackedVector2Array()
			)


static func _repeat(color: Color) -> PackedColorArray:
	return PackedColorArray([color, color, color, color])


static func _bone(joints: PackedVector2Array, index: int) -> Transform2D:
	return Transform2D(joints[index].angle_to_point(joints[index + 1]), joints[index])


## Returns what bone [param index] does to whatever is drawn on it.
static func _between(drawn: PackedVector2Array, joints: PackedVector2Array, index: int) -> Transform2D:
	return _bone(joints, index) * _bone(drawn, index).affine_inverse()


static func _find_piece(name_of: String) -> Piece:
	if not _pieces.has(name_of):
		_pieces[name_of] = _cut(name_of)
	return _pieces[name_of]


static func _cut(name_of: String) -> Piece:
	var piece: Piece = Piece.new()
	var area: Rect2 = FinisherArt.THINGS[name_of]
	var joints: PackedVector2Array = _bones[name_of]
	piece.texture = FinisherArt.find(name_of)
	for index: int in joints.size() - 1:
		piece.undone.append(_bone(joints, index).affine_inverse())
	var cells: Vector2i = Vector2i((area.size / CELL).ceil())
	for y: int in cells.y + 1:
		for x: int in cells.x + 1:
			var uv: Vector2 = Vector2(x, y) / Vector2(cells)
			piece.points.append(area.position + area.size * uv)
			piece.uvs.append(uv)
			_tie(piece, joints, piece.points[-1])
			if x < cells.x and y < cells.y:
				var corner: int = y * (cells.x + 1) + x
				var under: int = corner + cells.x + 1
				piece.indices.append_array([corner, corner + 1, under, corner + 1, under + 1, under])
	return piece


## Finds the bones that a corner follows: the closest one, and near a joint the one behind it too.
static func _tie(piece: Piece, joints: PackedVector2Array, point: Vector2) -> void:
	var best: int = 0
	var least: float = INF
	for index: int in joints.size() - 1:
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(point, joints[index], joints[index + 1])
		if near.distance_to(point) < least - 0.01:
			least = near.distance_to(point)
			best = index
	var way: Vector2 = joints[best].direction_to(joints[best + 1])
	var along: float = (point - joints[best]).dot(way)
	var left: float = joints[best].distance_to(joints[best + 1]) - along
	var other: int = best
	var share: float = 0.0
	if along < left and best > 0:
		other = best - 1
		share = 0.5 - 0.5 * clampf(along / BLEND, 0.0, 1.0)
	elif along >= left and best < joints.size() - 2:
		other = best + 1
		share = 0.5 - 0.5 * clampf(left / BLEND, 0.0, 1.0)
	piece.bone.append(best)
	piece.other.append(other)
	piece.share.append(share)
