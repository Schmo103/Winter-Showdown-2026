class_name EnemyHealth
extends Node2D
## A small bar over an enemy that was hurt, and the name of a boss.

const WIDTH: float = 34.0
const HEIGHT: float = 4.0
## How long the tip is, since the bar is a small red blade like those of the players.
const TIP: float = 5.0
const OVER_HEAD: float = 116.0
const COLD: Color = Color(0.3, 0.32, 0.4)
const BLOODY: Color = Color(0.72, 0.16, 0.24)
const EDGE: Color = Color(0.95, 0.56, 0.6)

@export var enemy: WaveEnemy

var _shown: float = -1.0


func _ready() -> void:
	z_index = 20


func _process(_delta: float) -> void:
	var share: float = 1.0
	if enemy.is_alive():
		share = enemy.body.vitals.health / enemy.body.get_most_health()
	visible = enemy.is_alive() and (share < 1.0 or enemy.kind.is_boss)
	if visible and not is_equal_approx(share, _shown):
		_shown = share
		queue_redraw()


func _draw() -> void:
	var size: float = enemy.kind.size if enemy.kind != null else 1.0
	var width: float = WIDTH * (2.0 if enemy.kind != null and enemy.kind.is_boss else 1.0)
	var place: Vector2 = Vector2(-width * 0.5, -OVER_HEAD * size)
	draw_colored_polygon(_cut_blade(place - Vector2.ONE * 1.5, width + 3.5, HEIGHT + 3.0), Ink.BLACK)
	draw_colored_polygon(_cut_blade(place, width, HEIGHT), COLD)
	var left: float = maxf(width * _shown, TIP + 0.5)
	draw_colored_polygon(_cut_blade(place, left, HEIGHT), BLOODY)
	draw_line(place + Vector2(0.0, 0.5), place + Vector2(left - TIP, 0.5), EDGE, 1.0)


## Returns the outline of a blade that points to the right.
func _cut_blade(place: Vector2, length: float, high: float) -> PackedVector2Array:
	return [
		place,
		place + Vector2(length - TIP, 0.0),
		place + Vector2(length, high),
		place + Vector2(0.0, high),
	]
