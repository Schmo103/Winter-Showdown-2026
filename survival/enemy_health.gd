class_name EnemyHealth
extends Node2D
## A small bar over an enemy that was hurt, and the name of a boss.

const WIDTH: float = 34.0
const HEIGHT: float = 3.0
const OVER_HEAD: float = 116.0
const BACK: Color = Color(0.05, 0.06, 0.1, 0.8)
const FILL: Color = Color(0.86, 0.27, 0.22)

@export var enemy: WaveEnemy

var _shown: float = -1.0


func _ready() -> void:
	z_index = 20


func _process(_delta: float) -> void:
	var share: float = 1.0
	if enemy.is_alive():
		share = enemy.body.vitals.health / enemy.body.rules.health
	visible = enemy.is_alive() and (share < 1.0 or enemy.kind.is_boss)
	if visible and not is_equal_approx(share, _shown):
		_shown = share
		queue_redraw()


func _draw() -> void:
	var size: float = enemy.kind.size if enemy.kind != null else 1.0
	var width: float = WIDTH * (2.0 if enemy.kind != null and enemy.kind.is_boss else 1.0)
	var place: Vector2 = Vector2(-width * 0.5, -OVER_HEAD * size)
	draw_rect(Rect2(place, Vector2(width, HEIGHT)).grow(1.0), BACK)
	draw_rect(Rect2(place, Vector2(width * _shown, HEIGHT)), FILL)
