@tool
class_name CutPicture
extends Node2D
## A large picture, or a shader without one, that leaves out what cannot be seen anyway: where it is
## empty, and where something nearer always hides it. A computer with a weak graphics card spends most
## of its time on such layers.
##
## [code]map/tools/cut_pictures.py[/code] finds the pieces. Run it again after changing a map or its
## pictures.

## Left empty for a material that needs no picture.
@export var texture: Texture2D:
	set(value):
		texture = value
		_forget()
## All of it, in pixels of the picture.
@export var whole: Rect2:
	set(value):
		whole = value
		_forget()
## What is drawn: x, y, width and height of each piece.
@export var pieces: PackedInt32Array:
	set(value):
		pieces = value
		_forget()
## Where the middle of the view may be for the pieces to be enough. Anywhere else all of the picture
## is drawn.
@export var seen_from: Rect2
## The most that the view may show to each side of its middle.
@export var most_view: Vector2

const STILL_PAINT: Shader = preload("res://map/still.gdshader")
## How many pixels of a shader's picture that stands still are for one of the map.
const STILL_SHARE: float = 0.5

var _mesh: ArrayMesh
var _is_cut: bool = false
## What a shader draws, once it was drawn into a picture, see [Detail].
var _still: SubViewport
var _shader: Material


func _ready() -> void:
	set_process(not Engine.is_editor_hint())
	# After the camera has moved.
	process_priority = 1
	if texture == null and not Engine.is_editor_hint():
		_shader = material
		add_to_group(Detail.GROUP)
		follow_detail()
		# Every map has one sky.
		Detail.show_extras.call_deferred()


## See [constant Detail.GROUP]. A shader that fills the screen costs a weak graphics chip more than all pictures
## together, so below the best level it is drawn only once.
func follow_detail() -> void:
	if Detail.is_full() or DisplayServer.get_name() == "headless":
		material = _shader
	else:
		if _still == null:
			_make_still()
		material = ShaderMaterial.new()
		(material as ShaderMaterial).shader = STILL_PAINT
	queue_redraw()


func _make_still() -> void:
	_still = SubViewport.new()
	_still.disable_3d = true
	_still.size = Vector2i(whole.size * STILL_SHARE)
	_still.render_target_update_mode = SubViewport.UPDATE_ONCE
	var all: Polygon2D = Polygon2D.new()
	all.polygon = [
		whole.position, Vector2(whole.end.x, whole.position.y), whole.end, Vector2(whole.position.x, whole.end.y)
	]
	all.material = _shader
	_still.add_child(all)
	add_child(_still)
	_still.canvas_transform = Transform2D(0.0, -whole.position).scaled(Vector2.ONE * STILL_SHARE)


func _process(_delta: float) -> void:
	var is_enough: bool = _is_enough()
	if is_enough != _is_cut:
		_is_cut = is_enough
		_forget()


func _is_enough() -> bool:
	if pieces.is_empty():
		return false
	var camera: Camera2D = get_viewport().get_camera_2d()
	if camera == null:
		return false
	var half: Vector2 = get_viewport_rect().size * 0.5 / camera.zoom
	return (
		seen_from.has_point(camera.get_screen_center_position())
		and half.x <= most_view.x
		and half.y <= most_view.y
	)


func _forget() -> void:
	_mesh = null
	queue_redraw()


func _draw() -> void:
	if _mesh == null:
		_mesh = _build()
	draw_mesh(_mesh, _still.get_texture() if material != _shader and _still != null else texture)


func _build() -> ArrayMesh:
	var rects: Array[Rect2] = [whole]
	if _is_cut:
		rects.clear()
		for at: int in range(0, pieces.size(), 4):
			rects.append(Rect2(pieces[at], pieces[at + 1], pieces[at + 2], pieces[at + 3]))
	var points: PackedVector2Array = []
	var places: PackedVector2Array = []
	var order: PackedInt32Array = []
	for rect: Rect2 in rects:
		var first: int = points.size()
		points.append_array([
			rect.position, Vector2(rect.end.x, rect.position.y),
			rect.end, Vector2(rect.position.x, rect.end.y),
		])
		order.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
	for point: Vector2 in points:
		places.append((point - whole.position) / whole.size)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = places
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	return mesh
