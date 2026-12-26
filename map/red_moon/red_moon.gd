class_name RedMoon
extends Node2D
## The night with the red moon that some finishers bring, see [FinisherPlay].
##
## The moon burns through the sky, and the night bursts out of it over the whole screen. When nobody wants it any
## more it is sucked back into the moon, from wherever it had got to. A map has one, right behind its backdrop:
## the night takes the backdrop's place, and the arena in front of it is painted in the colors of the night.
##
## Nothing of it costs anything by day. In full night there is less to draw than by day.

const GROUP: StringName = &"red_moon"
## Seconds until the night covers everything, and until it is gone again.
const COMES_IN: float = 0.5
const GOES_IN: float = 0.6
## How far it reaches then, in heights of the screen. Its slowest tongues are in the corners by then.
const FARTHEST: float = 1.7
## The night reaches this far while only the moon is there, and the share of the time that takes.
const MOON_REACH: float = 0.17
const MOON_SHARE: float = 0.28
## What the shaders take as night everywhere, see night.gdshaderinc.
const FULL: float = 3.0
## Size of the picture, and how much more of it there is than the screen shows, so that it can trail along.
const PICTURE: Vector2 = Vector2(1920.0, 1080.0)
const MARGIN: float = 1.08
## Where the moon is in the picture.
const MOON_AT: Vector2 = Vector2(0.5, 0.259)
## The camera is about this far from the middle of the map when the picture ends, in map pixels.
const TRAILS_FOR: Vector2 = Vector2(1000.0, 500.0)
## Widths of the picture that the clouds race along per second.
const CLOUD_SPEED: float = 0.035
## Drawn frames for which it is there without being seen when a map starts, so that the first night does not wait
## for its shaders and pictures.
const WARM_UP: int = 3

const NIGHT_PAINT: Shader = preload("res://map/red_moon/night_paint.gdshader")
const NOISE: Texture2D = preload("res://map/bell_gate/textures/sky_noise.png")
## Shaders of things in the arena that know the night themselves.
const KNOWING: Array[Shader] = [
	preload("res://map/bell_gate/flutter.gdshader"), preload("res://map/bell_gate/swing.gdshader"),
]

## What the night hides.
@export var backdrop: CanvasItem

## How much of its way the night has come, from 0 to 1.
var _progress: float = 0.0
var _wanted_by: Array[Node] = []
var _is_out: bool = false
var _warms_up: int = WARM_UP
var _drift: float = 0.0
## What is painted for the night only while it is there.
var _plain: Array[CanvasItem] = []
## Every material that has to know how far the night is.
var _materials: Array[ShaderMaterial] = []
var _night_paint: ShaderMaterial = ShaderMaterial.new()


## Returns the one of the map that is played on, or null.
static func find(tree: SceneTree) -> RedMoon:
	return tree.get_first_node_in_group(GROUP) as RedMoon


func _ready() -> void:
	add_to_group(GROUP)
	# It is placed every drawn frame, after the camera, like the backdrop.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_night_paint.shader = NIGHT_PAINT
	_materials = [material as ShaderMaterial, _night_paint]
	_collect(get_parent())
	for paint: ShaderMaterial in _materials:
		paint.set_shader_parameter(&"night_noise", NOISE)
	_bring_out()


func _exit_tree() -> void:
	# The materials of the map outlive it.
	_reach(0.0)


func _process(delta: float) -> void:
	if not _is_out:
		return
	var goal: float = 0.0 if _wanted_by.is_empty() else 1.0
	_progress = move_toward(_progress, goal, delta / (COMES_IN if goal > 0.0 else GOES_IN))
	_drift = fposmod(_drift + CLOUD_SPEED * delta, 1.0)
	_warms_up -= 1
	if _progress <= 0.0 and goal <= 0.0 and _warms_up <= 0:
		_put_away()
		return
	backdrop.visible = _progress < 1.0
	_fit()
	_reach(_find_reach())


## [param who] wants it to be night, until [method go] or until they are gone.
func come(who: Node) -> void:
	if who not in _wanted_by:
		_wanted_by.append(who)
		who.tree_exiting.connect(go.bind(who))
	_bring_out()


func go(who: Node) -> void:
	if who in _wanted_by:
		_wanted_by.erase(who)
		who.tree_exiting.disconnect(go.bind(who))


## Finds everything in the arena. Fire, smoke and snow stay as they are.
func _collect(from: Node) -> void:
	for child: Node in from.get_children():
		if child == self or child == backdrop or child.is_in_group(Detail.EXTRA_GROUP):
			continue
		var item: CanvasItem = child as CanvasItem
		if item != null:
			var paint: ShaderMaterial = item.material as ShaderMaterial
			if item.material == null:
				_plain.append(item)
			elif paint != null and paint.shader in KNOWING and paint not in _materials:
				_materials.append(paint)
		_collect(child)


func _bring_out() -> void:
	if _is_out:
		return
	_is_out = true
	visible = true
	for item: CanvasItem in _plain:
		item.material = _night_paint
	_fit()
	_reach(0.0)


func _put_away() -> void:
	_is_out = false
	visible = false
	backdrop.visible = true
	for item: CanvasItem in _plain:
		item.material = null
	_reach(0.0)


func _find_reach() -> float:
	if _progress >= 1.0:
		return FULL
	if _progress < MOON_SHARE:
		return MOON_REACH * sqrt(_progress / MOON_SHARE)
	var share: float = (_progress - MOON_SHARE) / (1.0 - MOON_SHARE)
	return lerpf(MOON_REACH, FARTHEST, share * share)


func _reach(far: float) -> void:
	var size: Vector2 = get_viewport_rect().size
	var moon: Vector2 = get_global_transform_with_canvas() * (PICTURE * MOON_AT) / size
	for paint: ShaderMaterial in _materials:
		paint.set_shader_parameter(&"night_from", moon)
		paint.set_shader_parameter(&"night_reach", far)
	(material as ShaderMaterial).set_shader_parameter(&"drift", _drift)


## Covers what the camera sees. The picture keeps its size on the screen, however close the camera is.
func _fit() -> void:
	var camera: Camera2D = get_viewport().get_camera_2d()
	if camera == null:
		return
	var view: Vector2 = get_viewport_rect().size / camera.zoom
	var middle: Vector2 = camera.get_screen_center_position()
	var share: float = maxf(view.x / PICTURE.x, view.y / PICTURE.y) * MARGIN
	# On a wide screen it is the lower end that does not fit, not the moon.
	var spare: Vector2 = PICTURE * share - view
	spare.y = minf(spare.y, view.y * (MARGIN - 1.0))
	var trails: Vector2 = (middle / TRAILS_FOR).clamp(-Vector2.ONE, Vector2.ONE)
	global_scale = Vector2.ONE * share
	global_position = middle - view * 0.5 - spare * (Vector2.ONE + trails) * 0.5


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, PICTURE), Color.WHITE)
