class_name IceCrystals
extends Node2D
## Ice that shoots out of the ground to say yes. Its origin is on the ground, in its middle.

const PICTURE: Texture2D = preload("res://ui/pictures/crystals.png")
const GROW_TIME: float = 0.35
const MELT_TIME: float = 0.2
const FLAT: Vector2 = Vector2(0.9, 0.02)

var is_grown: bool = false:
	set(value):
		if value == is_grown:
			return
		is_grown = value
		if _change != null:
			_change.kill()
		_change = create_tween()
		if is_grown:
			show()
			_change.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_change.tween_property(self, ^"scale", Vector2.ONE, GROW_TIME)
		else:
			_change.tween_property(self, ^"scale", FLAT, MELT_TIME)
			_change.tween_callback(hide)

var _change: Tween


func _ready() -> void:
	scale = FLAT
	hide()


func _draw() -> void:
	var size: Vector2 = PICTURE.get_size() * Ink.PICTURE_SCALE
	Ink.draw_picture(self, PICTURE, Vector2(-size.x * 0.5, -size.y))
