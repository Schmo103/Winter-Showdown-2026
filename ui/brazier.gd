class_name Brazier
extends Node2D
## A fire basket that is lit to say yes. Its feet are at its origin.

const CATCH_TIME: float = 0.3
const COLD: Color = Color(0.62, 0.65, 0.74)

var is_lit: bool = false:
	set(value):
		if value == is_lit:
			return
		is_lit = value
		_fire.visible = is_lit
		_basket.modulate = Color.WHITE if is_lit else COLD
		if is_lit:
			_fire.scale = Vector2(0.6, 0.2)
			create_tween().set_trans(Tween.TRANS_BACK).tween_property(
				_fire, ^"scale", Vector2.ONE, CATCH_TIME
			)

@onready var _fire: Polygon2D = $Fire
@onready var _basket: Sprite2D = $Basket


func _ready() -> void:
	_basket.modulate = COLD
