@tool
class_name SliceBox
extends StyleBox
## Frames something with a picture whose corners keep their size while the rest stretches.
##
## Unlike a [StyleBoxTexture] it can show the picture smaller than it is, which keeps it sharp on
## big screens.

@export var picture: Texture2D
## How much of each side is not stretched: left, top, right and bottom, as it is seen.
@export var sides: Vector4 = Vector4(16.0, 16.0, 16.0, 16.0)
## How far it reaches over the edges, on the same sides. For snow, and for the glow of embers.
@export var reach: Vector4 = Vector4.ZERO
@export var tint: Color = Color.WHITE


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	if picture == null:
		return
	var outer: Rect2 = rect.grow_individual(reach.x, reach.y, reach.z, reach.w)
	var full: Vector2 = picture.get_size()
	var share: float = minf(
		1.0,
		minf(outer.size.x / (sides.x + sides.z + 1.0), outer.size.y / (sides.y + sides.w + 1.0))
	)
	var seen: Vector4 = sides * share
	var source: Vector4 = sides / Ink.PICTURE_SCALE
	var to_x: PackedFloat32Array = [
		outer.position.x, outer.position.x + seen.x, outer.end.x - seen.z, outer.end.x
	]
	var to_y: PackedFloat32Array = [
		outer.position.y, outer.position.y + seen.y, outer.end.y - seen.w, outer.end.y
	]
	var from_x: PackedFloat32Array = [0.0, source.x, full.x - source.z, full.x]
	var from_y: PackedFloat32Array = [0.0, source.y, full.y - source.w, full.y]
	for row: int in 3:
		for column: int in 3:
			var place: Vector2 = Vector2(to_x[column], to_y[row])
			var part: Vector2 = Vector2(from_x[column], from_y[row])
			var size: Vector2 = Vector2(to_x[column + 1], to_y[row + 1]) - place
			if size.x <= 0.0 or size.y <= 0.0:
				continue
			picture.draw_rect_region(
				to_canvas_item,
				Rect2(place, size),
				Rect2(part, Vector2(from_x[column + 1], from_y[row + 1]) - part),
				tint
			)
