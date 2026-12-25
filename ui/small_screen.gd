class_name SmallScreen
extends Node
## Draws the whole game with fewer pixels than the screen has, and stretches that smoothly over it. A weak
## graphics chip takes about as long as there are pixels.
##
## Godot can only do that for 3D. So the window's own picture is made smaller behind its back, with everything in
## it scaled down as much, and a second one that covers the screen shows it. The mouse and the interface
## don't notice.

## How much smaller the picture is than the screen.
static var share: float = 1.0

static var _instance: SmallScreen

var _lines: int = 0
var _is_active: bool = false
var _screen: RID
var _canvas: RID
var _item: RID


## Draws [param root] with at most [param lines], or with all the screen has for 0.
static func show_lines(root: Window, lines: int) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not is_instance_valid(_instance):
		if lines == 0:
			return
		_instance = SmallScreen.new()
		_instance.name = &"SmallScreen"
		_instance._lines = lines
		root.add_child.call_deferred(_instance)
		return
	_instance._lines = lines
	_instance._fit()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_screen = RenderingServer.viewport_create()
	_canvas = RenderingServer.canvas_create()
	_item = RenderingServer.canvas_item_create()
	RenderingServer.viewport_set_disable_3d(_screen, true)
	RenderingServer.viewport_attach_canvas(_screen, _canvas)
	RenderingServer.canvas_item_set_parent(_item, _canvas)
	RenderingServer.canvas_item_set_default_texture_filter(
		_item, RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	)
	RenderingServer.viewport_set_update_mode(_screen, RenderingServer.VIEWPORT_UPDATE_ALWAYS)
	get_window().size_changed.connect(_fit)
	_fit()


func _exit_tree() -> void:
	_lines = 0
	_fit()
	for thing: RID in [_item, _canvas, _screen]:
		RenderingServer.free_rid(thing)


func _fit() -> void:
	# The window does its own part first.
	_fit_now.call_deferred()
	if not is_inside_tree() or is_queued_for_deletion():
		_fit_now()


func _fit_now() -> void:
	if not _screen.is_valid():
		return
	var window: Window = get_tree().root
	var full: Vector2i = window.size
	var picture: RID = window.get_viewport_rid()
	var least: int = mini(full.x, full.y)
	share = minf(float(_lines) / maxi(least, 1), 1.0) if _lines > 0 else 1.0
	var is_small: bool = share < 1.0
	var size: Vector2i = Vector2i((Vector2(full) * share).round())
	RenderingServer.viewport_set_size(picture, size.x, size.y)
	var shrunk: Transform2D = Transform2D.IDENTITY.scaled(Vector2(size) / Vector2(full))
	RenderingServer.viewport_set_global_canvas_transform(
		picture, shrunk * window.get_stretch_transform() * window.global_canvas_transform
	)
	window.oversampling_override = window.get_stretch_transform().get_scale().y * share if is_small else 0.0
	if is_small != _is_active:
		_is_active = is_small
		RenderingServer.viewport_set_active(_screen, is_small)
	var all: Rect2 = Rect2(Vector2.ZERO, full)
	RenderingServer.canvas_item_clear(_item)
	if not is_small:
		RenderingServer.viewport_attach_to_screen(_screen, Rect2(), DisplayServer.INVALID_WINDOW_ID)
		RenderingServer.viewport_attach_to_screen(picture, all, DisplayServer.MAIN_WINDOW_ID)
		return
	RenderingServer.viewport_set_size(_screen, full.x, full.y)
	RenderingServer.canvas_item_add_texture_rect(_item, all, RenderingServer.viewport_get_texture(picture))
	RenderingServer.viewport_attach_to_screen(picture, Rect2(), DisplayServer.INVALID_WINDOW_ID)
	RenderingServer.viewport_set_update_mode(picture, RenderingServer.VIEWPORT_UPDATE_ALWAYS)
	RenderingServer.viewport_attach_to_screen(_screen, all, DisplayServer.MAIN_WINDOW_ID)
