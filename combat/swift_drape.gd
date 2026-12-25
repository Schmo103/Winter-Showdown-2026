class_name SwiftDrape
extends GarmentDrape
## Does exactly what [GarmentDrape] does, but in one method without calls, so that it is quick and can
## be worked out next to other cloth. See [SwiftCloth], which does the same for cloth that hangs.
##
## When an update of the addon changes [GarmentDrape], this has to change with it. The test in
## [code]combat/tools/swift_cloth_test.gd[/code] tells whether both still agree.

## Whether there is a step that still has to be done.
var is_waiting: bool = false

var _delta: float = 0.0
var _bone: Transform2D = Transform2D.IDENTITY
var _joints: Array[Joint] = []
var _lean: float = 0.0
var _flare: float = 0.0
var _flutter: float = 0.0
var _upright: float = 1.0
var _downs: PackedFloat32Array = []
var _ground: GroundProfile


func step(
	delta: float,
	bone: Transform2D,
	hips: Transform2D,
	joints: Array[Joint],
	pull: Vector2,
	flutter: float,
	ground: GroundProfile
) -> void:
	if delta <= 0.0:
		return
	_clock = fmod(_clock + delta, 1000.0)
	_delta = minf(delta, 0.05)
	_bone = bone
	_joints = joints
	_upright = 1.0 - smoothstep(0.0, TIPPED_OVER, absf(hips.get_rotation()))
	_lean = clampf(pull.x, -MOST_LEAN, MOST_LEAN)
	_flare = clampf(pull.y, -MOST_FLARE * 0.2, MOST_FLARE)
	_flutter = flutter * _upright
	_downs = _down_angles(hips, 1.0 - _upright, joints)
	_ground = ground if ground != null and ground.has_ground() else null
	is_waiting = true
	if not SwiftCloth.waits:
		solve()


## Does the step that was asked for last. It touches nothing but this cloth, and reads the ground.
func solve() -> void:
	is_waiting = false
	var delta: float = _delta
	var placed: PackedVector2Array = _bone * _grid
	var columns: int = _columns
	var rows: int = _rows
	var loose: int = _loose
	var fitted: int = _fitted
	var upright: float = _upright
	var downs: PackedFloat32Array = _downs
	var ground: GroundProfile = _ground
	var heights: PackedFloat32Array = []
	var edges: PackedFloat32Array = []
	var breaks: PackedByteArray = []
	var is_level: bool = true
	var ground_reach: float = 1.0
	if ground != null:
		heights = ground._heights
		edges = ground._edges
		breaks = ground._breaks
		is_level = ground._is_level
		ground_reach = ground._reach

	# The joints, each value in an array of its own.
	var joint_count: int = _joints.size()
	var joint_places: PackedVector2Array = []
	var joint_radii: PackedFloat64Array = []
	var joint_reaches: PackedFloat64Array = []
	var joint_thighs: PackedByteArray = []
	for joint: Joint in _joints:
		joint_places.append(joint.place)
		joint_radii.append(joint.radius)
		joint_reaches.append(joint.reach)
		joint_thighs.append(1 if joint.is_thigh else 0)

	var library: RefCounted = QuickMath.library
	for which: int in 2:
		var edge: Edge = _front if which == 0 else _back
		var side: float = edge.side
		var column: int = edge.column
		var angles: PackedFloat32Array = edge.angles
		var lengths: PackedFloat32Array = edge.lengths
		var swings: PackedFloat32Array = edge.swings
		var speeds: PackedFloat32Array = edge.speeds
		var line: PackedVector2Array = edge.line
		edge.swings = PackedFloat32Array()
		edge.speeds = PackedFloat32Array()
		edge.line = PackedVector2Array()

		var push: float = (_lean * side + _flare) * upright
		if library != null:
			var done: Array = library.call(
				&"lay_edge",
				[angles, lengths, swings, speeds, line, downs],
				placed,
				[joint_places, joint_radii, joint_reaches, joint_thighs],
				[heights, edges, breaks],
				PackedFloat64Array([
					delta, side, column, columns, rows, loose, fitted, push, _clock, _flutter, _rate,
					_max_bend, 1.0 if is_level else 0.0, ground_reach
				])
			)
			edge.swings = done[0]
			edge.speeds = done[1]
			edge.line = done[2]
			continue

		# As in _swing.
		for row: int in range(fitted, rows):
			var low: float = float(row - fitted + 1) / (rows - fitted)
			var wave: float = sin(_clock * FLUTTER_RATE - row * 0.75) * side
			var goal: float = push * lerpf(0.45, 1.0, low) + wave * FLUTTER * _flutter * low
			var rate: float = lerpf(TOP_RATE, HEM_RATE, low) * _rate * TAU
			var speed: float = speeds[row] + rate * rate * delta * (goal - swings[row])
			speed /= 1.0 + 2.0 * SWING_DAMPING * rate * delta + rate * rate * delta * delta
			speeds[row] = speed
			swings[row] += speed * delta

		# As in _lay.
		for row: int in loose:
			line[row] = placed[row * columns + column]
		var spot: Vector2 = line[loose - 1]
		var above: float = -INF
		var length: float = 0.0
		for row: int in range(loose, rows):
			var outward: Vector2 = Vector2(side, 0.0)
			var down: Vector2 = Vector2.DOWN
			if downs[row] != 0.0:
				outward = outward.rotated(downs[row])
				down = down.rotated(downs[row])
			var free: float = 0.0
			if row < fitted:
				var piece: Vector2 = placed[row * columns + column]
				piece -= placed[(row - 1) * columns + column]
				free = atan2(piece.dot(outward), piece.dot(down))
			else:
				free = angles[row] + swings[row]
			var angle: float = maxf(free, above - _max_bend)
			for index: int in joint_count:
				var way: Vector2 = joint_places[index] - spot
				var ahead: float = way.dot(down)
				var reach: float = joint_reaches[index]
				if ahead < 0.0 and length >= reach * PASSED:
					angle = maxf(angle, 0.0)
					continue
				# As in _angle_over.
				var over: float = atan2(way.dot(outward), ahead)
				over += asin(minf(joint_radii[index] / maxf(way.length(), 0.01), 1.0))
				var most: float = KNEE_LIFT
				if joint_thighs[index] == 0:
					most = SHIN_LIFT_AHEAD if side > 0.0 else SHIN_LIFT_BEHIND
				var start: float = most - LIFT_SOFTNESS
				if over > start:
					over = most - LIFT_SOFTNESS * exp((start - over) / LIFT_SOFTNESS)
				if over > BEHIND or ahead < 0.0:
					over *= 1.0 - smoothstep(reach, reach * PASSED, length)
				angle = maxf(angle, over)
			if row >= fitted and angle > free:
				var swing: float = angle - angles[row]
				var speed: float = (swing - swings[row]) / delta
				speeds[row] = clampf(speed, -FASTEST_SEND, FASTEST_SEND)
				swings[row] = swing
			above = angle
			length += lengths[row]
			spot += (outward * sin(angle) + down * cos(angle)) * lengths[row]
			if ground != null:
				# As in GroundProfile.height_at.
				var height: float = heights[0]
				if not is_level:
					var last: int = heights.size() - 1
					var place: float = (
						clampf((spot.x + ground_reach) / (2.0 * ground_reach), 0.0, 1.0) * last
					)
					var left: int = mini(int(place), last - 1)
					var part: float = place - left
					if breaks[left] == 1:
						height = heights[left] if part < edges[left] else heights[left + 1]
					elif heights[left] == GroundProfile.NONE:
						height = GroundProfile.NONE
					else:
						height = lerpf(heights[left], heights[left + 1], part)
				spot.y = minf(spot.y, height)
			line[row] = spot
		edge.swings = swings
		edge.speeds = speeds
		edge.line = line

	var front_line: PackedVector2Array = _front.line
	var back_line: PackedVector2Array = _back.line
	var front_drops: PackedFloat32Array = _front.drops
	var back_drops: PackedFloat32Array = _back.drops
	placed.resize(loose * columns)
	for row: int in range(loose, rows):
		var back: Vector2 = back_line[row]
		var across: Vector2 = front_line[row] - back
		placed.append_array(Transform2D(across, -across.orthogonal(), back) * _spreads[row])
		var lifts: Vector2 = (
			Vector2(
				maxf(front_drops[row] - (front_line[row].y - front_line[loose - 1].y), 0.0),
				maxf(back_drops[row] - (back_line[row].y - back_line[loose - 1].y), 0.0)
			)
			* upright
		)
		if lifts != Vector2.ZERO:
			for index: int in range(row * columns, placed.size()):
				placed[index].y += lifts.dot(_sags[index])
	points = placed
