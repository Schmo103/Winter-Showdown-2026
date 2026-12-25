class_name StillPicture
extends Control
## Keeps a picture of something in the interface that takes many steps to draw but seldom changes, and shows
## that instead. It is made again when the original draws itself again, moves or changes its size.

## Room for what is drawn outside of the original's box, in pixels of the interface.
const ROOM: float = 6.0
const PAINT: Shader = preload("res://ui/still_picture.gdshader")

static var _paint: ShaderMaterial

var _original: Control
var _view: SubViewport
var _is_late: bool = false


## Puts a picture of [param original] in its place. The original stays what it is for everyone who uses it:
## it can be changed, shown and hidden as before.
static func keep(original: Control) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var still: StillPicture = StillPicture.new()
	still._original = original
	still.name = original.name + "Picture"
	still.mouse_filter = Control.MOUSE_FILTER_IGNORE
	still.visible = original.visible
	still.custom_minimum_size = original.custom_minimum_size
	still.size_flags_horizontal = original.size_flags_horizontal
	still.size_flags_vertical = original.size_flags_vertical
	var place: int = original.get_index()
	var parent: Node = original.get_parent()
	parent.add_child(still)
	parent.move_child(still, place)
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		still.set_anchor(side, original.get_anchor(side))
		still.set_offset(side, original.get_offset(side))
	still.grow_horizontal = original.grow_horizontal
	still.grow_vertical = original.grow_vertical
	still._take()


func _take() -> void:
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = PAINT
	material = _paint
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_view = SubViewport.new()
	_view.disable_3d = true
	_view.transparent_bg = true
	_view.gui_disable_input = true
	_view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	_original.reparent(_view, false)
	_original.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_original.position = Vector2.ZERO
	_original.draw.connect(_renew)
	_original.visibility_changed.connect(_follow)
	_original.minimum_size_changed.connect(_follow)
	resized.connect(_renew)
	get_viewport().size_changed.connect(_renew)
	add_to_group(Detail.GROUP)
	set_notify_transform(true)
	_follow()
	_renew()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_renew()


func _follow() -> void:
	visible = _original.visible
	custom_minimum_size = _original.get_combined_minimum_size()


## See [constant Detail.GROUP].
func follow_detail() -> void:
	# The screen changes at the end of this frame.
	_renew.call_deferred()


## Asks for a new picture. Many things can change at once, but it is made once.
func _renew() -> void:
	if not _is_late:
		_is_late = true
		_make.call_deferred()


func _make() -> void:
	_is_late = false
	if not is_inside_tree():
		return
	_original.size = size
	var to_screen: Transform2D = _to_screen()
	var seen: Rect2 = to_screen * Rect2(Vector2.ZERO, size).grow(ROOM)
	# The pixels of the picture lie exactly on those of the screen.
	var corner: Vector2 = seen.position.floor()
	_view.size = Vector2i((seen.end.ceil() - corner).max(Vector2.ONE * 2.0))
	_view.canvas_transform = Transform2D(0.0, -corner) * to_screen
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()


## Returns where this is among the pixels that are drawn, see [SmallScreen].
func _to_screen() -> Transform2D:
	var screen: Transform2D = get_viewport().get_final_transform().scaled(Vector2.ONE * SmallScreen.share)
	return screen * get_global_transform_with_canvas()


func _draw() -> void:
	var to_screen: Transform2D = _to_screen()
	var pixels: Vector2 = -_view.canvas_transform.origin + to_screen.origin
	var box: Rect2 = Rect2(pixels.round(), _view.size)
	draw_texture_rect(_view.get_texture(), to_screen.affine_inverse() * box, false)
