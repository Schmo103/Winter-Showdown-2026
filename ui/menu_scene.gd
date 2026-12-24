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
	var window: Vector2 = get_viewport_rect().size
	var zoom: float = maxf(window.x / SIZE.x, window.y / SIZE.y)
	scale = Vector2.ONE * zoom
	# The weapons stand low on the right, so rather the sky is cut off.
	position = (window - SIZE * zoom) * Vector2(0.5, 0.7)
