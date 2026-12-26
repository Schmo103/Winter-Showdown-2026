@tool
class_name PlantedRib
extends Control
## A rib beside the menu that stands in the snow of the valley behind it. Its lower end is under a heap
## of snow. In a high window, where the shore is further down, more of the rib is above the ground.

const RIB: Texture2D = preload("res://ui/pictures/rib.png")
const RIB_SIZE: Vector2 = Vector2(190.0, 660.0)
## The foot in the picture of the heap, see RIB_FEET and HEAP_REACH in paint_menu_scene.py.
const HEAP_FOOT: Vector2 = Vector2(118.0, 44.0)
## How far down it goes into the ground, measured from its top, and where its middle is there: at the
## lowest window, and for every step further down.
const FOOT_HEIGHT: float = 400.0
const FOOT_MIDDLES: Array[float] = [22.0, 27.0, 36.0, 53.0, 72.0]
const FOOT_STEP: float = 60.0
## How far the shore reaches down on the left of the valley, in the measures of [MenuScene].
const SHORE: float = 604.0

## The snow around it.
@export var heap: Texture2D:
	set(value):
		heap = value
		queue_redraw()
## The one on the right is bent the other way.
@export var is_right: bool = false:
	set(value):
		is_right = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	get_viewport().size_changed.connect(queue_redraw)


## How far below its top the ground is.
func _get_foot() -> float:
	if Engine.is_editor_hint():
		return FOOT_HEIGHT
	var window: Vector2 = get_viewport_rect().size
	var ground: float = (MenuScene.get_place(window) * Vector2(0.0, SHORE)).y
	return clampf(ground - position.y, FOOT_HEIGHT, RIB_SIZE.y - 20.0)


func _draw() -> void:
	var foot: float = _get_foot()
	var step: float = (foot - FOOT_HEIGHT) / FOOT_STEP
	var before: int = mini(int(step), FOOT_MIDDLES.size() - 2)
	var middle: float = lerpf(FOOT_MIDDLES[before], FOOT_MIDDLES[before + 1], step - before)
	if is_right:
		draw_set_transform(Vector2(RIB_SIZE.x, 0.0), 0.0, Vector2(-1.0, 1.0))
		middle = RIB_SIZE.x - middle
	Ink.draw_part(self, RIB, Vector2.ZERO, Rect2(0.0, 0.0, RIB_SIZE.x, foot))
	draw_set_transform(Vector2.ZERO)
	if heap != null:
		Ink.draw_picture(self, heap, Vector2(middle, foot) - HEAP_FOOT)
