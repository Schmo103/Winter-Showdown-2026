@tool
class_name SmallPicture
extends Texture2D
## Shows a picture smaller than it is, for icons that a [Theme] draws at their full size.

@export var picture: Texture2D
@export_range(0.1, 1.0, 0.05) var scale: float = Ink.PICTURE_SCALE
@export var tint: Color = Color.WHITE


func _get_width() -> int:
	return roundi(picture.get_width() * scale) if picture != null else 1


func _get_height() -> int:
	return roundi(picture.get_height() * scale) if picture != null else 1


func _has_alpha() -> bool:
	return true


func _draw(to_canvas_item: RID, pos: Vector2, modulate: Color, transpose: bool) -> void:
	_draw_rect(to_canvas_item, Rect2(pos, get_size()), false, modulate, transpose)


func _draw_rect(
	to_canvas_item: RID, rect: Rect2, _tile: bool, modulate: Color, transpose: bool
) -> void:
	if picture != null:
		picture.draw_rect(to_canvas_item, rect, false, modulate * tint, transpose)
