class_name BuffSign
extends RefCounted
## The carved sign of each [Buff], drawn with a few strokes so that it is read at any size.

## The strokes of each sign, from -10 to 10 in both directions.
const STROKES: Dictionary[int, Array] = {
	# A sword.
	Buff.Id.EDGE: [
		[Vector2(0, 9), Vector2(0, 5)], [Vector2(-5, 4), Vector2(5, 4)],
		[Vector2(-2, 4), Vector2(-2, -6), Vector2(0, -10), Vector2(2, -6), Vector2(2, 4)],
	],
	# A hammer.
	Buff.Id.HEAVY: [
		[Vector2(-8, -9), Vector2(8, -9), Vector2(8, -2), Vector2(-8, -2), Vector2(-8, -9)],
		[Vector2(0, -2), Vector2(0, 10)],
	],
	# The tip of a spear.
	Buff.Id.POINT: [
		[Vector2(-5, -1), Vector2(0, -10), Vector2(5, -1), Vector2(0, 3), Vector2(-5, -1)],
		[Vector2(0, 3), Vector2(0, 10)], [Vector2(0, -6), Vector2(0, 0)],
	],
	# A boot.
	Buff.Id.BOOT: [
		[
			Vector2(-6, -9), Vector2(1, -9), Vector2(1, 1), Vector2(8, 4), Vector2(9, 8), Vector2(-6, 8),
			Vector2(-6, -9)
		],
		[Vector2(-6, -4), Vector2(1, -4)],
	],
	# A flame with a crack.
	Buff.Id.RAGE: [
		[
			Vector2(0, 9), Vector2(-7, 4), Vector2(-6, -3), Vector2(-3, 0), Vector2(0, -10),
			Vector2(4, -2), Vector2(6, -4), Vector2(7, 4), Vector2(0, 9)
		],
		[Vector2(0, -2), Vector2(-2, 3), Vector2(2, 4), Vector2(0, 9)],
	],
	# A drop of blood.
	Buff.Id.HEALTH: [
		[
			Vector2(0, -10), Vector2(5, -1), Vector2(6, 4), Vector2(3, 8), Vector2(-3, 8),
			Vector2(-6, 4), Vector2(-5, -1), Vector2(0, -10)
		],
		[Vector2(-3, 3), Vector2(3, 3)], [Vector2(0, 0), Vector2(0, 6)],
	],
	# A breastplate.
	Buff.Id.ARMOR: [
		[
			Vector2(-8, -8), Vector2(-3, -9), Vector2(0, -5), Vector2(3, -9), Vector2(8, -8),
			Vector2(6, 2), Vector2(7, 8), Vector2(-7, 8), Vector2(-6, 2), Vector2(-8, -8)
		],
		[Vector2(0, -5), Vector2(0, 8)], [Vector2(-6, 2), Vector2(6, 2)],
	],
	# A tree with its roots.
	Buff.Id.LIMBS: [
		[Vector2(0, -10), Vector2(0, 4)], [Vector2(-7, -8), Vector2(0, -2), Vector2(7, -8)],
		[Vector2(-8, 10), Vector2(-3, 7), Vector2(0, 4), Vector2(3, 7), Vector2(8, 10)],
		[Vector2(0, 4), Vector2(0, 10)],
	],
	# Two fangs.
	Buff.Id.LEECH: [
		[Vector2(-9, -7), Vector2(9, -7)], [Vector2(-7, -7), Vector2(-4, 5), Vector2(-1, -7)],
		[Vector2(1, -7), Vector2(4, 5), Vector2(7, -7)], [Vector2(-4, 8), Vector2(-4, 10)],
		[Vector2(4, 8), Vector2(4, 10)],
	],
	# A skull.
	Buff.Id.TROPHY: [
		[
			Vector2(-4, 9), Vector2(-4, 4), Vector2(-8, 1), Vector2(-8, -5), Vector2(-4, -9),
			Vector2(4, -9), Vector2(8, -5), Vector2(8, 1), Vector2(4, 4), Vector2(4, 9), Vector2(-4, 9)
		],
		[Vector2(-5, -2), Vector2(-2, -2)], [Vector2(2, -2), Vector2(5, -2)], [Vector2(0, 5), Vector2(0, 9)],
	],
	# The sun coming up.
	Buff.Id.RISE: [
		[Vector2(-10, 6), Vector2(10, 6)],
		[Vector2(-6, 6), Vector2(-5, 1), Vector2(0, -2), Vector2(5, 1), Vector2(6, 6)],
		[Vector2(0, -5), Vector2(0, -10)], [Vector2(-6, -3), Vector2(-9, -6)],
		[Vector2(6, -3), Vector2(9, -6)],
	],
	# Lungs.
	Buff.Id.LUNGS: [
		[Vector2(0, -10), Vector2(0, -3)],
		[Vector2(0, -3), Vector2(-3, -5), Vector2(-8, 1), Vector2(-8, 8), Vector2(-2, 6), Vector2(-2, -1)],
		[Vector2(0, -3), Vector2(3, -5), Vector2(8, 1), Vector2(8, 8), Vector2(2, 6), Vector2(2, -1)],
	],
	# A feather.
	Buff.Id.LIGHT: [
		[Vector2(-8, 10), Vector2(7, -9)],
		[
			Vector2(7, -9), Vector2(8, -2), Vector2(2, 5), Vector2(-4, 6), Vector2(-5, -1), Vector2(0, -7),
			Vector2(7, -9)
		],
		[Vector2(1, -1), Vector2(-4, -1)], [Vector2(1, -1), Vector2(2, 4)],
	],
	# Always further.
	Buff.Id.SWIFT: [
		[Vector2(-9, -8), Vector2(-2, 0), Vector2(-9, 8)], [Vector2(-2, -8), Vector2(5, 0), Vector2(-2, 8)],
		[Vector2(5, -8), Vector2(10, 0), Vector2(5, 8)],
	],
	# Blades that cross.
	Buff.Id.PARRY: [
		[Vector2(-8, 9), Vector2(8, -9)], [Vector2(8, 9), Vector2(-8, -9)],
		[Vector2(-9, 3), Vector2(-3, 9)], [Vector2(9, 3), Vector2(3, 9)],
	],
	# A tower shield.
	Buff.Id.WALL: [
		[
			Vector2(-7, -9), Vector2(7, -9), Vector2(7, 3), Vector2(0, 10), Vector2(-7, 3), Vector2(-7, -9)
		],
		[Vector2(-7, -3), Vector2(7, -3)], [Vector2(0, -9), Vector2(0, -3)],
		[Vector2(-3, -3), Vector2(-3, 7)], [Vector2(3, -3), Vector2(3, 7)],
	],
}


## Draws the sign of [param id], [param size] high and wide, around [param middle].
static func draw_on(
	canvas: CanvasItem, id: int, middle: Vector2, size: float, color: Color
) -> void:
	var width: float = maxf(size * 0.075, 1.6)
	var place: Transform2D = Transform2D(0.0, Vector2.ONE * size / 20.0, 0.0, middle)
	for tint: Color in [Ink.BLACK, color]:
		for stroke: Array in STROKES[id]:
			var points: PackedVector2Array = place * PackedVector2Array(stroke)
			canvas.draw_polyline(points, tint, width * 2.6 if tint == Ink.BLACK else width, true)
