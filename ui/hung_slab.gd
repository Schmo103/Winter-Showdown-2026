class_name HungSlab
extends PanelContainer
## A slab with snow on it, let down on two chains.

const CHAIN: Texture2D = preload("res://ui/pictures/chain.png")
const CHAIN_SIZE: Vector2 = Vector2(18.0, 224.0)
const SNOW: Texture2D = preload("res://ui/pictures/snow_cap.png")
const SNOW_SIZE: Vector2 = Vector2(400.0, 36.0)
const SNOW_SIDE: float = 60.0
const INSET: float = 44.0

## How far up the chains go.
@export var chain_length: float = 448.0


func _draw() -> void:
	for x: float in [INSET - CHAIN_SIZE.x * 0.5, size.x - INSET - CHAIN_SIZE.x * 0.5]:
		var y: float = 4.0
		while y > -chain_length:
			y -= CHAIN_SIZE.y
			Ink.draw_picture(self, CHAIN, Vector2(x, y))
	# The ends of the snow stay as they are, what is between them fills the width.
	var width: float = size.x + 4.0
	var middle: float = width - SNOW_SIDE * 2.0
	var at: Vector2 = Vector2(-2.0, -8.0)
	Ink.draw_part(self, SNOW, at, Rect2(0.0, 0.0, SNOW_SIDE, SNOW_SIZE.y))
	var source: Rect2 = Rect2(SNOW_SIDE, 0.0, SNOW_SIZE.x - SNOW_SIDE * 2.0, SNOW_SIZE.y)
	draw_texture_rect_region(
		SNOW,
		Rect2(at + Vector2(SNOW_SIDE, 0.0), Vector2(middle, SNOW_SIZE.y)),
		Rect2(source.position / Ink.PICTURE_SCALE, source.size / Ink.PICTURE_SCALE)
	)
	Ink.draw_part(
		self, SNOW, at + Vector2(width - SNOW_SIDE, 0.0),
		Rect2(SNOW_SIZE.x - SNOW_SIDE, 0.0, SNOW_SIDE, SNOW_SIZE.y)
	)
