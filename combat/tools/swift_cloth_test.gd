extends SceneTree
## Checks that [SwiftCloth] and [SwiftDrape] move exactly like the cloth of the addon, and says how long both take.
## Start it with: godot --headless --path . -s res://combat/tools/swift_cloth_test.gd

const SHEETS: int = 60
const TICKS: int = 120
const COLUMNS: int = 6
const ROWS: int = 9


func _init() -> void:
	var library: RefCounted = QuickMath.library
	print("Compiled library: ", "found" if library != null else "not found")
	var compiled: float = _compare() if library != null else 0.0
	QuickMath.library = null
	print("Without it:")
	var scripted: float = _compare()
	# The library may round the last digit of some numbers in another way.
	quit(0 if scripted == 0.0 and compiled < 0.01 else 1)


func _compare() -> float:
	var furthest: float = 0.0
	var times: Vector2i = Vector2i.ZERO
	for sheet: int in SHEETS:
		seed(sheet)
		var pair: Array[VerletCloth] = [VerletCloth.new(), SwiftCloth.new()]
		var grid: PackedVector2Array = []
		for row: int in ROWS:
			for column: int in COLUMNS:
				grid.append(Vector2(column * 5.0 - 20.0 + row, row * 7.0))
		var fitted: int = randi_range(1, 3)
		var bend: float = randf_range(0.3, 1.5)
		var stiffness: float = randf_range(0.0, 0.2)
		for cloth: VerletCloth in pair:
			cloth.reset(grid, COLUMNS)
			cloth.pinned_rows = fitted
			cloth.max_bend = bend
			cloth.stiffness = stiffness
		var sides: PackedInt32Array = []
		for column: int in COLUMNS:
			sides.append(randi_range(-1, 1))
		var place: Vector2 = Vector2.ZERO
		for tick: int in TICKS:
			place += Vector2(sin(tick * 0.1 + sheet) * 6.0, cos(tick * 0.17) * 3.0)
			var target: PackedVector2Array = Transform2D(sin(tick * 0.2) * 0.4, place) * grid
			var limbs: Array[VerletCloth.Capsule] = []
			for limb: int in sheet % 4:
				var hip: Vector2 = place + Vector2(limb * 4.0 - 10.0, 10.0)
				var knee: Vector2 = hip + Vector2(sin(tick * 0.3 + limb) * 20.0, 25.0)
				limbs.append(VerletCloth.Capsule.new(hip, knee, 5.0, sides))
			var floors: PackedFloat32Array = []
			if sheet % 3 == 0:
				floors.resize(grid.size())
				floors.fill(45.0)
			var delta: float = 1.0 / 60.0 if tick % 9 else 1.0 / 25.0
			var wind: Vector2 = Vector2(randf_range(-200.0, 200.0), 0.0)
			for index: int in 2:
				var start: int = Time.get_ticks_usec()
				pair[index].step(delta, target, Vector2(0.0, 900.0), limbs, floors, wind)
				times[index] += Time.get_ticks_usec() - start
			for index: int in grid.size():
				furthest = maxf(furthest, pair[0].points[index].distance_to(pair[1].points[index]))
	furthest = maxf(furthest, _compare_drapes())
	print("Furthest apart: ", furthest)
	print("Microseconds per step: addon ", times.x / (SHEETS * TICKS), ", swift ", times.y / (SHEETS * TICKS))
	return furthest


## Returns how far apart cloth that goes around the legs gets.
func _compare_drapes() -> float:
	var furthest: float = 0.0
	var times: Vector2i = Vector2i.ZERO
	for sheet: int in SHEETS:
		seed(sheet)
		var part: ClothPart = ClothPart.new()
		part.columns = COLUMNS
		part.rows = ROWS
		part.fitted_rows = randi_range(1, 3)
		part.stiffness = randf_range(0.0, 0.2)
		var grid: PackedVector2Array = []
		for row: int in ROWS:
			for column: int in COLUMNS:
				grid.append(Vector2(12.0 - column * 5.0 + row * 0.5, row * 7.0 - 60.0))
		var pair: Array[GarmentDrape] = [GarmentDrape.new(), SwiftDrape.new()]
		for drape: GarmentDrape in pair:
			drape.setup(part, grid, grid, -55.0)
			drape.reset(Transform2D.IDENTITY)
		var ground: GroundProfile = GroundProfile.new()
		ground._reach = 80.0
		for spot: int in GroundProfile.SPOTS:
			ground._heights.append(sin(spot * 0.9) * 20.0 if sheet % 2 else 0.0)
			ground._edges.append(0.3)
		if sheet % 4 == 1:
			ground._heights[3] = GroundProfile.NONE
		ground._remember_shape()
		for tick: int in TICKS:
			var turn: float = sin(tick * 0.05) * (2.0 if sheet % 3 == 0 else 0.2)
			var bone: Transform2D = Transform2D(turn, Vector2(sin(tick * 0.1), 0.0) * 4.0)
			var hips: Transform2D = Transform2D(turn, Vector2(0.0, -50.0))
			var joints: Array[GarmentDrape.Joint] = []
			for leg: int in 2:
				var knee: Vector2 = Vector2.DOWN.rotated(sin(tick * 0.3 + leg * PI)) * 25.0
				var foot: Vector2 = Vector2.DOWN.rotated(cos(tick * 0.3 + leg * PI) - 0.4) * 25.0
				joints.append(GarmentDrape.Joint.new(hips.origin + knee, 5.0, true, 25.0))
				joints.append(GarmentDrape.Joint.new(hips.origin + knee + foot, 4.0, false, 50.0))
			var pull: Vector2 = Vector2(sin(tick * 0.07), cos(tick * 0.11))
			for index: int in 2:
				var start: int = Time.get_ticks_usec()
				pair[index].step(1.0 / 60.0, bone, hips, joints, pull, 0.7, ground)
				times[index] += Time.get_ticks_usec() - start
			for index: int in grid.size():
				furthest = maxf(furthest, pair[0].points[index].distance_to(pair[1].points[index]))
	print("Microseconds per drape: addon ", times.x / (SHEETS * TICKS), ", swift ", times.y / (SHEETS * TICKS))
	return furthest
