class_name MenuScene
extends Node2D
## The valley behind the main menu: mountains, a frozen lake, and old weapons in the snow. It always
## fills the window. Only the clouds, the mist and the snowfall move: fine ink lines flicker when they
## are shifted by parts of a pixel.

const SIZE: Vector2 = Vector2(1280, 720)


func _ready() -> void:
	get_viewport().size_changed.connect(_fill_window)
	_fill_window()


func _fill_window() -> void:
	var window: Vector2 = get_viewport_rect().size
	var zoom: float = maxf(window.x / SIZE.x, window.y / SIZE.y)
	scale = Vector2.ONE * zoom
	# The weapons stand low on the right, so rather the sky is cut off.
	position = (window - SIZE * zoom) * Vector2(0.5, 0.7)
