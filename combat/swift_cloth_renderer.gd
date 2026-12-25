@tool
class_name SwiftClothRenderer
extends ClothPartRenderer
## Draws a [ClothPart] as [ClothPartRenderer] does, but moves it with a [SwiftCloth] or a
## [SwiftDrape]. These may be worked out later, together with those of all other fighters. See
## [ClothCrew].


## A [ClothPartRenderer.Piece] ready to be drawn, for cloth in one flat color.
class Shape:
	extends RefCounted
	var feather: float = 1.0
	var outline: PackedVector2Array = []
	## The outline, and behind it the same where its edge has faded out.
	var points: PackedVector2Array = []
	## Of the inside. Empty if the outline crosses itself.
	var triangles: PackedInt32Array = []
	var tints: PackedColorArray = []
	## Where the points were when the cloth was painted.
	var painted: PackedVector2Array = []


## The bone the cloth hangs on while its step still has to be done.
var _waiting_on: Node2D
var _to_local: Transform2D = Transform2D.IDENTITY
## One for each piece, and whether they show the cloth as it is now.
var _shapes: Array[Shape] = []
var _are_shapes_ready: bool = false
## The room that the cloth takes up.
var _reach: Rect2 = Rect2()


func setup(
	part: ClothPart,
	definition: CharacterDefinition,
	rest: Dictionary[StringName, Transform2D],
	style: ArtStyle
) -> void:
	super(part, definition, rest, style)
	_cloth = SwiftCloth.new()
	_shapes.clear()
	for piece: Piece in _pieces:
		_shapes.append(Shape.new())


func _create_drape(
	definition: CharacterDefinition,
	rest: Dictionary[StringName, Transform2D],
	rest_grid: PackedVector2Array
) -> void:
	super(definition, rest, rest_grid)
	var hip_height: float = INF
	for leg: Dictionary in _colliders:
		if leg[&"is_thigh"]:
			# As it was before a sleeve made the leg thicker.
			var bone: BoneDefinition = definition.rig.find_bone(leg[&"name"])
			var radius: float = measure_thickness(definition.parts, bone) * THICKNESS_SHARE
			hip_height = minf(hip_height, rest[leg[&"name"]].origin.y - radius)
	_drape = SwiftDrape.new()
	_drape.setup(_part, _rest_grid, rest_grid, hip_height)


func update_pose(bones: Dictionary[StringName, Node2D], context: MotionContext) -> void:
	_waiting_on = bones.get(_part.bone_name)
	super(bones, context)
	if is_waiting():
		_to_local = global_transform.affine_inverse()
		for index: int in _pieces.size():
			_shapes[index].feather = SoftBrush.feather_on(_pieces[index].canvas)


## Returns the room that the cloth took up after its last step.
func get_reach() -> Rect2:
	return _reach


## Returns whether there is a step of the cloth to do.
func is_waiting() -> bool:
	if _drape != null:
		return (_drape as SwiftDrape).is_waiting
	return (_cloth as SwiftCloth).is_waiting


## Does the step, and works out what to draw. This may run next to that of other cloth.
func solve() -> void:
	var grid: PackedVector2Array = []
	if _drape != null:
		(_drape as SwiftDrape).solve()
		grid = _drape.points
	else:
		(_cloth as SwiftCloth).solve()
		grid = _to_local * _cloth.points
	var least: Vector2 = grid[0]
	var most: Vector2 = least
	for point: Vector2 in grid:
		least = least.min(point)
		most = most.max(point)
	_reach = Rect2(least, most - least)
	for index: int in _pieces.size():
		if _pieces[index].paint != null and _is_flat():
			_shape(_shapes[index], _pieces[index].paint.corners, grid)


## Returns whether the cloth has only one color below its details.
func _is_flat() -> bool:
	return _painter._shade_amount <= 0.0 and _painter._shadow.a <= 0.0 and _painter._light.a <= 0.0


## Works out [param shape] around [param corners] of the cloth at [param grid]. It is what
## [method PartPainter.draw_area] comes to for flat parts, in one go. See [SwiftCloth] for why.
func _shape(shape: Shape, corners: SheetPoints, grid: PackedVector2Array) -> void:
	var library: RefCounted = QuickMath.library
	if library != null:
		var done: Array = library.call(
			&"outline", corners._corners, corners._within, corners._columns, grid, _part.smoothing,
			shape.feather
		)
		shape.outline = done[0]
		shape.triangles = done[1]
		if not shape.triangles.is_empty():
			shape.points = done[2]
		return
	# As in SheetPoints.placed.
	var places: PackedInt32Array = corners._corners
	var shares: PackedVector2Array = corners._within
	var wide: int = corners._columns
	var count: int = places.size()
	var around: PackedVector2Array = []
	around.resize(count)
	for index: int in count:
		var place: int = places[index]
		var share: Vector2 = shares[index]
		var upper: Vector2 = grid[place].lerp(grid[place + 1], share.x)
		place += wide
		around[index] = upper.lerp(grid[place].lerp(grid[place + 1], share.x), share.y)

	# As in ShapeSmoothing.smooth_closed.
	var area: PackedVector2Array = around
	var steps: int = _part.smoothing
	if count >= 3 and steps > 0:
		area = PackedVector2Array()
		area.resize(count * (steps + 1))
		var before: Vector2 = around[count - 1]
		var from: Vector2 = around[0]
		var to: Vector2 = around[1]
		var next: int = 0
		for index: int in count:
			var after: Vector2 = around[(index + 2) % count]
			var slope: Vector2 = (to - before) * 0.5
			var bend: Vector2 = before - 2.5 * from + 2.0 * to - 0.5 * after
			var twist: Vector2 = (3.0 * from - before - 3.0 * to + after) * 0.5
			area[next] = from
			for step: int in range(1, steps + 1):
				var t: float = float(step) / float(steps + 1)
				area[next + step] = from + (slope + (bend + twist * t) * t) * t
			next += steps + 1
			before = from
			from = to
			to = after
		count = area.size()
	shape.outline = area
	shape.triangles = Geometry2D.triangulate_polygon(area)
	if shape.triangles.is_empty():
		return

	# As in SoftBrush.outward_normals.
	var feather: float = shape.feather
	if Geometry2D.is_polygon_clockwise(area):
		feather = -feather
	var points: PackedVector2Array = area.duplicate()
	points.resize(count * 2)
	var side: Vector2 = Vector2.UP
	var sides: PackedVector2Array = []
	sides.resize(count)
	for index: int in count:
		var along: Vector2 = area[index + 1 if index + 1 < count else 0] - area[index]
		if along.length_squared() > 0.000001:
			side = along.normalized().orthogonal()
		sides[index] = side
	var last: Vector2 = side
	for index: int in count:
		side = sides[index]
		var middle: Vector2 = (last + side).normalized()
		if middle == Vector2.ZERO:
			middle = side
		var length: float = minf(1.0 / maxf(middle.dot(side), 0.001), SoftBrush.MAX_MITER)
		points[count + index] = area[index] + middle * length * feather
		last = side
	shape.points = points


## Shows the cloth after its step was done.
func finish_update() -> void:
	if _drape != null:
		_show(_drape.points, bone_transform(_waiting_on))
	else:
		_redraw_from_world(_waiting_on)
	_are_shapes_ready = _is_flat()


func _redraw_from_world(anchor: Node2D) -> void:
	if not (_cloth as SwiftCloth).is_waiting:
		super(anchor)


func _show(local_points: PackedVector2Array, place: Transform2D) -> void:
	if _drape == null or not (_drape as SwiftDrape).is_waiting:
		super(local_points, place)


func _redraw() -> void:
	_are_shapes_ready = false
	super()


## Paints the cloth, unless it is painted already. See [SwiftShapeRenderer].
func paint_ahead() -> void:
	for piece: Piece in _pieces:
		if piece.paint == null:
			var feather: float = SwiftShapeRenderer.feather_on(piece.canvas)
			var look: Array = ["cloth", PaintCache.settings_of(_part), piece.columns, feather]
			look.append(_painter.get_look())
			piece.paint = PaintCache.fetch(look, _create_paint.bind(piece.columns, feather))
			piece.details.show_model(piece.paint.details)
			piece.canvas.queue_redraw()


func forget_paint() -> void:
	for piece: Piece in _pieces:
		piece.paint = null
	for shape: Shape in _shapes:
		shape.tints.clear()
	_redraw()


func _draw_area(piece: Piece) -> void:
	paint_ahead()
	var shape: Shape = _shapes[_pieces.find(piece)]
	if not _are_shapes_ready or piece.paint == null or shape.triangles.is_empty():
		super(piece)
		return
	var count: int = shape.outline.size()
	if shape.tints.size() != count * 2:
		shape.tints.resize(count * 2)
		shape.tints.fill(_painter.fill)
		for index: int in range(count, count * 2):
			shape.tints[index].a = 0.0
		shape.painted = piece.paint.painted_outline + piece.paint.painted_outline
	piece.outline = shape.outline
	var triangles: PackedInt32Array = shape.triangles.duplicate()
	triangles.append_array(SoftBrush._edge_triangles(count))
	RenderingServer.canvas_item_add_triangle_array(
		piece.canvas.get_canvas_item(), triangles, shape.points, shape.tints, shape.painted
	)
	if not piece.paint.details.meshes.is_empty():
		piece.details.set_value(&"grid", _local_points)
		piece.details.set_reach(_reach)
