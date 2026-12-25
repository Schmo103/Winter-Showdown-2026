@tool
class_name SwiftBendRenderer
extends BendPartRenderer
## Draws a [BendPart] as [BendPartRenderer] does. But how each bone moves what is around it is worked
## out once for the whole body, not again for each sleeve, trouser leg and boot.


## How the bones of one body moved from their rest pose. See [method TiedPoints.bends].
class Moves:
	extends RefCounted
	## Whether they are up to date.
	var are_known: bool = false
	## Where the bones are in rig space.
	var places: Array[Transform2D] = []
	var bends: PackedVector4Array = []
	## Whether each bone has another size than at rest.
	var stretched: PackedByteArray = []
	var _names: Array[StringName] = []
	var _rest_origins: PackedVector2Array = []
	var _rest_turns: PackedFloat32Array = []

	func _init(bones: Array[BoneDefinition], rest: Dictionary[StringName, Transform2D]) -> void:
		for bone: BoneDefinition in bones:
			_names.append(bone.name)
			_rest_origins.append(rest[bone.name].origin)
			_rest_turns.append(rest[bone.name].get_rotation())
		bends.resize(bones.size())
		stretched.resize(bones.size())

	func find(bone: StringName) -> int:
		return _names.find(bone)

	func update() -> void:
		for bone: int in _names.size():
			var at: Transform2D = places[bone]
			var turn: float = at.get_rotation() - _rest_turns[bone]
			var half: Vector2 = Vector2.from_angle(wrapf(turn, -PI, PI) / 2.0)
			var shift: Vector2 = at.origin - _rest_origins[bone].rotated(turn)
			bends[bone] = Vector4(
				half.x,
				half.y,
				(shift.x * half.x + shift.y * half.y) / 2.0,
				(shift.y * half.x - shift.x * half.y) / 2.0
			)
			var is_own_size: bool = (
				at.y.is_equal_approx(-at.x.orthogonal())
				and is_equal_approx(at.x.length_squared(), 1.0)
			)
			stretched[bone] = 0 if is_own_size else 1
		are_known = true


## Set by the character before [method update_pose]. Without it everything is as in the addon.
var moves: Moves
## The room it takes up in rig space since it was last moved the quick way.
var room: Rect2 = Rect2()
## Where in it the bones of this part are.
var _places_in_moves: PackedInt32Array = []


func update_pose(bones: Dictionary[StringName, Node2D], context: MotionContext) -> void:
	var is_quick: bool = moves != null and moves.are_known and _paint != null
	if not is_quick or _is_stretched or not _shows_moves():
		super(bones, context)


## Moves the part. Returns false if a bone has another size, which is not done here.
func _shows_moves() -> bool:
	if _places_in_moves.is_empty():
		for bone_name: StringName in _bones:
			_places_in_moves.append(moves.find(bone_name))
	for place: int in _places_in_moves:
		if moves.stretched[place] == 1:
			return false
	var bends: PackedVector4Array = []
	room = Rect2()
	var rooms: Array[Rect2] = _paint_points._rooms
	var first: Vector4 = moves.bends[_places_in_moves[0]]
	for index: int in _places_in_moves.size():
		var place: int = _places_in_moves[index]
		var bend: Vector4 = moves.bends[place]
		if bend.x * first.x + bend.y * first.y < 0.0:
			bend = -bend
		bends.append(bend)
		if rooms[index].has_area():
			var moved: Rect2 = moves.places[place] * rooms[index]
			room = room.merge(moved) if room.has_area() else moved
	_posed.set_value(&"bends", bends)
	if _drawn_shift != Vector2.ZERO:
		_drawn_shift = Vector2.ZERO
		_posed.set_value(&"shift", Vector2.ZERO)
	_posed.set_reach(room.grow(1.0))
	return true


## Paints the part, unless it is painted already. See [SwiftShapeRenderer].
func paint_ahead() -> void:
	if _paint == null:
		_draw()


func forget_paint() -> void:
	_paint = null
	queue_redraw()


func _draw() -> void:
	if _paint == null and not _transforms.is_empty():
		var outline: PackedVector2Array = ShapeSmoothing.smooth_closed(
			_part.points, _part.smoothing
		)
		_paint = _painter.paint(outline, SwiftShapeRenderer.feather_on(self))
		_paint_points = _tie(_paint.points)
		_posed.show_model(PaintCache.fetch(["bent", _paint, _paint_points], _create_model))
		_move_points()
