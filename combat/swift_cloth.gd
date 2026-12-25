class_name SwiftCloth
extends VerletCloth
## Does exactly what [VerletCloth] does, in about two thirds of the time.
##
## The steps of the addon call each other for every pass, limb and point, and in GDScript the calls
## cost more than the math. Here all of it is one long method without calls, on local variables. That
## also lets several sheets be worked out at the same time, see [ClothCrew].
##
## On most computers the steps themselves are done by a compiled library, see [QuickMath].
##
## When an update of the addon changes [VerletCloth], this has to change with it. The test in
## [code]combat/tools/swift_cloth_test.gd[/code] tells whether both still agree.

## How much longer than high the slopes above and below a limb are.
const STEEP_ABOVE: float = sqrt(1.0 + Capsule.SLOPE_ABOVE * Capsule.SLOPE_ABOVE)
const STEEP_BELOW: float = sqrt(1.0 + Capsule.SLOPE_BELOW * Capsule.SLOPE_BELOW)

## While this is true, [method step] only takes note of what to do, and [method solve] does it.
static var waits: bool = false

## Whether there is a step that still has to be done.
var is_waiting: bool = false

var _delta: float = 0.0
var _target: PackedVector2Array = []
var _gravity: Vector2 = Vector2.ZERO
var _capsules: Array[Capsule] = []
var _floors: PackedFloat32Array = []
var _air_velocity: Vector2 = Vector2.ZERO


func step(
	delta: float,
	target: PackedVector2Array,
	gravity: Vector2,
	capsules: Array[Capsule],
	floors: PackedFloat32Array,
	air_velocity: Vector2 = Vector2.ZERO
) -> void:
	if points.size() != target.size() or columns == 0 or delta <= 0.0:
		return
	_delta = delta
	_target = target
	_gravity = gravity
	_capsules = capsules
	_floors = floors
	_air_velocity = air_velocity
	is_waiting = true
	if not waits:
		solve()


## Does the step that was asked for last. It touches nothing but this sheet.
func solve() -> void:
	is_waiting = false
	var frame: float = minf(_delta, MAX_FRAME)
	var steps: int = maxi(ceili(frame / MAX_SUBSTEP - 0.01), 1)
	var delta: float = frame / steps
	var wide: int = columns
	var at: PackedVector2Array = points
	points = PackedVector2Array()
	var speeds: PackedVector2Array = _velocities
	_velocities = PackedVector2Array()
	var target: PackedVector2Array = _target
	var last: PackedVector2Array = _last_target
	var lengths: PackedFloat32Array = _segment_lengths
	var spans: PackedFloat32Array = _span_squares
	var gaps: PackedFloat32Array = _row_gaps
	var floors: PackedFloat32Array = _floors
	var size: int = at.size()
	var rows: int = size / wide
	var pinned: int = clampi(pinned_rows, 1, maxi(rows, 1)) * wide
	var keep: float = pow(1.0 - clampf(drag, 0.0, 1.0), delta * 60.0)
	var spring: float = clampf(stiffness, 0.0, 1.0) * 3600.0 * delta
	var slowed: Transform2D = Transform2D(
		Vector2(keep, 0.0),
		Vector2(0.0, keep),
		_air_velocity - _air_velocity * keep + _gravity * delta
	)
	var straightness: float = cos(clampf(max_bend, 0.0, PI) * 0.5)
	var closest: float = straightness * straightness
	var hangs: PackedVector2Array = []
	var has_hangs: bool = pinned == wide and size > wide
	if has_hangs:
		hangs.resize(wide)

	# The limbs, each value in an array of its own.
	var limbs: int = _capsules.size()
	var glides: bool = _last_capsules.size() == limbs
	var starts: PackedVector2Array = []
	var ends: PackedVector2Array = []
	var last_starts: PackedVector2Array = []
	var last_ends: PackedVector2Array = []
	var radii: PackedFloat64Array = []
	for limb: int in limbs:
		var capsule: Capsule = _capsules[limb]
		var earlier: Capsule = _last_capsules[limb] if glides else capsule
		starts.append(capsule.start)
		ends.append(capsule.end)
		last_starts.append(earlier.start)
		last_ends.append(earlier.end)
		radii.append(capsule.radius)
	# The columns that each limb holds on one side.
	var held_limbs: PackedInt32Array = []
	var held_columns: PackedInt32Array = []
	var held_sides: PackedInt32Array = []
	for limb: int in limbs:
		var sides: PackedInt32Array = _capsules[limb].sides
		for column: int in mini(sides.size(), wide):
			if sides[column] != 0:
				held_limbs.append(limb)
				held_columns.append(column)
				held_sides.append(sides[column])
	var held: int = held_limbs.size()

	var library: RefCounted = QuickMath.library
	if library != null:
		var done: Array = library.call(
			&"hang",
			[at, speeds, target, last, lengths, spans, gaps, floors],
			[starts, ends, last_starts, last_ends, radii, held_limbs, held_columns, held_sides],
			PackedFloat64Array([
				steps, delta, wide, pinned, keep, spring, straightness, 1.0 if glides else 0.0
			]),
			slowed.origin
		)
		at = done[0]
		speeds = done[1]
		steps = 0

	for index: int in steps:
		var share: float = float(index + 1) / steps
		var before: PackedVector2Array = at.duplicate()
		speeds = slowed * speeds
		for spot: int in pinned:
			at[spot] = last[spot].lerp(target[spot], share)
		for spot: int in range(pinned, size):
			var here: Vector2 = at[spot]
			var goal: Vector2 = last[spot].lerp(target[spot], share)
			at[spot] = here + (speeds[spot] + (goal - here) * spring) * delta
		if has_hangs:
			for column: int in wide:
				var upper: Vector2 = last[column].lerp(target[column], share)
				var lower: int = column + wide
				hangs[column] = upper - (last[lower].lerp(target[lower], share) - upper)

		for _pass: int in PASSES:
			# Neighboring columns, as in _hold_rows_together.
			for start: int in range(pinned, size, wide):
				var left: Vector2 = Vector2.ZERO
				var here: Vector2 = at[start]
				for spot: int in range(start, start + wide - 1):
					var right: Vector2 = at[spot + 1]
					var rest: float = gaps[spot]
					if rest > 0.0:
						var between: Vector2 = right - here
						var square: float = between.length_squared()
						rest *= rest
						if square < rest * LEAST_SQUARE or square > rest * MOST_SQUARE:
							rest = gaps[spot]
							var distance: float = maxf(between.length(), 0.0001)
							var wanted: float = clampf(
								distance, rest * ROW_SQUEEZE, rest * ROW_STRETCH
							)
							between *= (distance - wanted) / distance * ROW_STRENGTH * 0.5
							here += between
							right -= between
						if spot > start:
							var uneven: Vector2 = ((left + right) * 0.5 - here) * ROW_EVENNESS
							here += uneven
							uneven *= 0.5
							at[spot - 1] = left - uneven
							right -= uneven
					at[spot] = here
					left = here
					here = right
				at[start + wide - 1] = here

			# Lengths and bends, as in _hold_columns.
			for column: int in wide:
				var above: Vector2 = at[pinned - wide + column]
				var top: Vector2 = at[maxi(pinned - 2 * wide, 0) + column]
				var above_share: float = 0.0
				var top_share: float = 0.0
				for spot: int in range(pinned + column, size, wide):
					var here: Vector2 = at[spot]
					var length: float = lengths[spot]
					var fix: Vector2 = here - above
					fix *= length / (fix.length() + 0.000001) - 1.0
					here += fix * (1.0 - above_share)
					above -= fix * above_share
					var span: float = spans[spot]
					if span > 0.0:
						var apart: float = top.distance_squared_to(here)
						if apart < span * closest or apart > span:
							var distance: float = maxf(sqrt(apart), 0.0001)
							span = sqrt(span)
							fix = here - top
							fix *= clampf(distance, span * straightness, span) / distance - 1.0
							here += fix * (1.0 - top_share)
							if top_share > 0.0:
								at[spot - 2 * wide] = top - fix * top_share
					elif has_hangs:
						var from_top: Vector2 = here - hangs[column]
						var nearest: float = 2.0 * length * straightness
						if from_top.length() < nearest:
							here += from_top.normalized() * (nearest - from_top.length())
					at[spot - wide] = above
					top = above
					above = here
					top_share = above_share
					above_share = 0.5
				at[size - wide + column] = above

			# Limbs, as in _keep_clear and Capsule.push_for.
			var placed: int = -1
			var from: Vector2 = Vector2.ZERO
			var to: Vector2 = Vector2.ZERO
			var radius: float = 0.0
			var normal: Vector2 = Vector2.ZERO
			var clear_right: float = 0.0
			var clear_left: float = 0.0
			for hold: int in held:
				var side: int = held_sides[hold]
				if held_limbs[hold] != placed:
					placed = held_limbs[hold]
					from = last_starts[placed].lerp(starts[placed], share) if glides else starts[placed]
					to = last_ends[placed].lerp(ends[placed], share) if glides else ends[placed]
					radius = radii[placed]
					clear_right = maxf(from.x, to.x) + radius * STEEP_ABOVE
					clear_left = minf(from.x, to.x) - radius * STEEP_ABOVE
					normal = (to - from).orthogonal().normalized()
					if normal.x < 0.0:
						normal = -normal
				var rise: float = to.y - from.y
				for spot: int in range(wide + held_columns[hold], size, wide):
					var here: Vector2 = at[spot]
					if here.x > clear_right if side > 0 else here.x < clear_left:
						continue
					var height: float = here.y
					var reach: float = 0.0
					var away: float = absf(height - from.y)
					if height > from.y:
						if away * STEEP_BELOW < radius * Capsule.SLOPE_BELOW:
							reach = from.x * side + sqrt(radius * radius - away * away)
						else:
							reach = from.x * side + radius * STEEP_BELOW - away * Capsule.SLOPE_BELOW
					elif away * STEEP_ABOVE < radius * Capsule.SLOPE_ABOVE:
						reach = from.x * side + sqrt(radius * radius - away * away)
					else:
						reach = from.x * side + radius * STEEP_ABOVE - away * Capsule.SLOPE_ABOVE
					var other: float = 0.0
					away = absf(height - to.y)
					if height > to.y:
						if away * STEEP_BELOW < radius * Capsule.SLOPE_BELOW:
							other = to.x * side + sqrt(radius * radius - away * away)
						else:
							other = to.x * side + radius * STEEP_BELOW - away * Capsule.SLOPE_BELOW
					elif away * STEEP_ABOVE < radius * Capsule.SLOPE_ABOVE:
						other = to.x * side + sqrt(radius * radius - away * away)
					else:
						other = to.x * side + radius * STEEP_ABOVE - away * Capsule.SLOPE_ABOVE
					reach = maxf(reach, other)
					if absf(rise) > 0.001:
						var out: Vector2 = normal * side
						var along: float = (height - from.y - out.y * radius) / rise
						if along > 0.0 and along < 1.0:
							var edge: float = lerpf(from.x, to.x, along) + out.x * radius
							reach = maxf(reach, edge * side)
					var push: float = maxf(reach - here.x * side, 0.0) * side
					if push != 0.0:
						here.x += push
						at[spot] = here
						here = before[spot]
						here.x += push
						before[spot] = here

			if not floors.is_empty():
				for spot: int in range(maxi(pinned, wide), size):
					var here: Vector2 = at[spot]
					var depth: float = here.y - floors[spot]
					if depth > 0.0:
						here.y = floors[spot]
						at[spot] = here
						here = before[spot]
						here.y -= depth
						before[spot] = here

		for spot: int in range(pinned, size):
			speeds[spot] = (at[spot] - before[spot]) / delta

	points = at
	_velocities = speeds
	_last_target = target.duplicate()
	_last_capsules = _capsules.duplicate()
