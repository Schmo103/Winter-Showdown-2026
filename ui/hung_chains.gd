@tool
class_name HungChains
extends Control
## Two chains from top to bottom, for something that hangs between them.

const CHAIN: Texture2D = preload("res://ui/pictures/chain.png")
const CHAIN_SIZE: Vector2 = Vector2(18.0, 224.0)

## How far the chains are from the sides.
@export var inset: float = 26.0:
	set(value):
		inset = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	for x: float in [inset - CHAIN_SIZE.x * 0.5, size.x - inset - CHAIN_SIZE.x * 0.5]:
		var y: float = 0.0
		while y < size.y:
			var length: float = minf(CHAIN_SIZE.y, size.y - y)
			Ink.draw_part(self, CHAIN, Vector2(x, y), Rect2(0.0, 0.0, CHAIN_SIZE.x, length))
			y += CHAIN_SIZE.y
