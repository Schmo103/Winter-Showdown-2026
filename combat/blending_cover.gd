class_name BlendingCover
extends RefCounted
## Finds how much room drawn parts take up, to put the "BlendingReset" of [PartLayers] over all of them.
##
## The addon guesses that from where the parts hang, which is too little for a long weapon or a cape. When the
## reset is out of the picture while something longer still sticks into it, Godot's Compatibility renderer
## leaves blending off: a black box shows around the character, and around whatever is drawn next.

## Room for the ink around the parts, in character pixels.
const INK: float = 4.0


## Returns the room that [param drawn] takes up in its own space. Empty if it is not known yet.
static func room_of(drawn: Node2D) -> Rect2:
	if drawn is SwiftBendRenderer and (drawn as SwiftBendRenderer).room.has_area():
		return (drawn as SwiftBendRenderer).room
	if drawn is BendPartRenderer:
		var bent: BendPartRenderer = drawn as BendPartRenderer
		return bent._paint_points.reach(bent._transforms) if bent._paint_points != null else Rect2()
	if drawn is SwiftClothRenderer and (drawn as SwiftClothRenderer).get_reach().has_area():
		return (drawn as SwiftClothRenderer).get_reach()
	if drawn is ClothPartRenderer:
		return around((drawn as ClothPartRenderer)._local_points)
	if drawn is ShapePartRenderer:
		return around((drawn as ShapePartRenderer)._outline)
	return Rect2()


static func around(points: PackedVector2Array) -> Rect2:
	if points.is_empty():
		return Rect2()
	var least: Vector2 = points[0]
	var most: Vector2 = least
	for point: Vector2 in points:
		least = least.min(point)
		most = most.max(point)
	return Rect2(least, most - least)


## The same as [method room_of] for a sleeve or a trouser leg that was never drawn.
static func _room_before_paint(bent: BendPartRenderer) -> Rect2:
	if bent._transforms.is_empty():
		return Rect2()
	return bent._tie(bent._part.points).reach(bent._transforms)


## Puts the reset of [param layers] over everything in [param room], in the space of the layers.
static func put_over(layers: PartLayers, room: Rect2) -> void:
	# The addon adds some room of its own.
	layers._cover_with_reset(room.grow(INK - PartLayers.PART_REACH))


## The same for parts that never move again.
static func cover_all(layers: PartLayers) -> void:
	var room: Rect2 = Rect2()
	for layer: PartLayers.Layer in layers._layers:
		var own: Rect2 = layer.item.transform * room_of(layer.item)
		if not own.has_area() and layer.item is BendPartRenderer:
			own = _room_before_paint(layer.item as BendPartRenderer)
		if own.has_area():
			room = room.merge(own) if room.has_area() else own
	if room.has_area():
		put_over(layers, room)
