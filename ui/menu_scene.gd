class_name MenuScene
extends Node2D
## The valley behind the main menu: mountains, a frozen lake, and old weapons in the snow. It always
## fills the window. Only the clouds, the mist and the snowfall move: fine ink lines flicker when they
## are shifted by parts of a pixel.

const SIZE: Vector2 = Vector2(1280, 720)
const SNOW: String = "res://ui/pictures/menu_snow.png"
## The same for players who want no blood.
const CLEAN_SNOW: String = "res://ui/pictures/menu_snow_clean.png"

@onready var _snow: Sprite2D = $Front/Picture


func _ready() -> void:
	add_to_group(Gore.GROUP)
	follow_gore()
	get_viewport().size_changed.connect(_fill_window)
	_fill_window()


## See [constant Gore.GROUP].
func follow_gore() -> void:
	_snow.texture = load(SNOW if Gore.has_blood() else CLEAN_SNOW)


func _fill_window() -> void:
	transform = get_place(get_viewport_rect().size)


## Where the valley is in a window of the size [param window].
static func get_place(window: Vector2) -> Transform2D:
	var zoom: float = maxf(window.x / SIZE.x, window.y / SIZE.y)
	# The weapons stand low on the right, so rather the sky is cut off.
	return Transform2D(0.0, Vector2.ONE * zoom, 0.0, (window - SIZE * zoom) * Vector2(0.5, 0.7))
