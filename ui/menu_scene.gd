class_name MenuScene
extends Node2D
## The valley behind the main menu: mountains, a frozen lake, and old weapons in the snow. It always
## fills the window, and what is near moves a little more than what is far, as if one stood there
## and breathed.

const SIZE: Vector2 = Vector2(1280, 720)
## Some of the picture hangs over every edge, so that nothing shows beside it when it moves.
const SPARE: float = 1.02
## How far the snow in front moves, and how long that takes.
const SWAY: Vector2 = Vector2(7.0, 2.0)
const SWAY_TIME: float = 19.0

var _time: float = 0.0

@onready var _valley: Node2D = $Valley
@onready var _front: Node2D = $Front


func _ready() -> void:
	get_viewport().size_changed.connect(_fill_window)
	_fill_window()


func _process(delta: float) -> void:
	_time += delta
	var turn: float = _time * TAU / SWAY_TIME
	var shift: Vector2 = Vector2(sin(turn), sin(turn * 2.0)) * SWAY
	_front.position = shift
	_valley.position = shift * 0.3


func _fill_window() -> void:
	var window: Vector2 = get_viewport_rect().size
	var zoom: float = maxf(window.x / SIZE.x, window.y / SIZE.y) * SPARE
	scale = Vector2.ONE * zoom
	# The weapons stand low on the right, so rather the sky is cut off.
	position = (window - SIZE * zoom) * Vector2(0.5, 0.7)
