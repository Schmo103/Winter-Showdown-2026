class_name DragonHealth
extends Node2D
## The bar over a [Dragon], in the style of [EnemyHealth].

const WIDTH: float = 96.0
const OVER_BACK: float = 150.0

@export var dragon: Dragon

var _shown: float = -1.0


func _ready() -> void:
	z_index = 20


func _process(_delta: float) -> void:
	visible = dragon.is_alive()
	if not visible:
		return
	var share: float = dragon.body.vitals.health / dragon.body.get_most_health()
	if not is_equal_approx(share, _shown):
		_shown = share
		queue_redraw()


func _draw() -> void:
	EnemyHealth.draw_bar(self, Vector2(-WIDTH * 0.5, -OVER_BACK), WIDTH, _shown)
