class_name TouchIcons
extends RefCounted
## The pictures on the buttons of the [TouchControls]. The blows look like those of the [ComboStrip], so
## that a combo can be read off the buttons.

enum Icon { THRUST, HEAVY, OVERHEAD, UNDERHAND, BLOCK, KICK, JUMP, ROLL, DASH, LOCK, PAUSE }

const INK: float = 5.0
const STEEL: Color = ComboStrip.STEEL
const STEEL_SHADE: Color = ComboStrip.STEEL_SHADE
const LEATHER: Color = Color(0.5, 0.37, 0.27)
const LEATHER_SHADE: Color = Color(0.3, 0.21, 0.17)
const BONE: Color = Color(0.86, 0.82, 0.73)
const BONE_SHADE: Color = Color(0.55, 0.5, 0.44)
const BLOWS: Dictionary[Icon, AttackBook.Kind] = {
	Icon.THRUST: AttackBook.Kind.THRUST,
	Icon.OVERHEAD: AttackBook.Kind.OVERHEAD,
	Icon.UNDERHAND: AttackBook.Kind.UNDERHAND,
}
## The two heavy blows on one button, above and below each other.
const HEAVY_APART: Vector2 = Vector2(0.0, -23.0)
const HEAVY_SIZE: float = 0.75
const SHIELD_SIZE: float = 0.8
const SHIELD: PackedVector2Array = [
	Vector2(-17, -19), Vector2(0, -23), Vector2(17, -19), Vector2(16, 3), Vector2(0, 22), Vector2(-16, 3)
]
const SHIELD_SHADE: PackedVector2Array = [
	Vector2(0, -23), Vector2(17, -19), Vector2(16, 3), Vector2(0, 22)
]
const BOOT: PackedVector2Array = [
	Vector2(-13, -21), Vector2(5, -21), Vector2(5, 1), Vector2(20, 6), Vector2(24, 18), Vector2(-14, 18)
]
const BOOT_SHADE: PackedVector2Array = [
	Vector2(-13, 11), Vector2(22, 11), Vector2(24, 18), Vector2(-14, 18)
]
## Points up, and a dash has two of them that point to the side.
const CHEVRON: PackedVector2Array = [
	Vector2(0, -12), Vector2(19, 7), Vector2(12, 14), Vector2(0, 2), Vector2(-12, 14), Vector2(-19, 7)
]
const CHEVRON_SHADE: PackedVector2Array = [
	Vector2(0, -12), Vector2(19, 7), Vector2(12, 14), Vector2(0, 2)
]
const BAR: PackedVector2Array = [Vector2(-5, -17), Vector2(5, -17), Vector2(5, 17), Vector2(-5, 17)]
const BAR_SHADE: PackedVector2Array = [Vector2(1, -17), Vector2(5, -17), Vector2(5, 17), Vector2(1, 17)]
const RING: Texture2D = ReachCursor.MARKS
const RING_SIZE: float = 48.0
const ROLL_RADIUS: float = 16.0
const ROLL_FROM: float = deg_to_rad(-70.0)
const ROLL_TO: float = deg_to_rad(190.0)
const ROLL_TIP: PackedVector2Array = [Vector2(-5, -13), Vector2(12, 0), Vector2(-5, 13)]


## Draws [param icon] around [param place], [param grown] times as big as it is made.
static func draw(canvas: CanvasItem, icon: Icon, place: Vector2, grown: float) -> void:
	if BLOWS.has(icon):
		ComboStrip.draw_blow(canvas, BLOWS[icon], place, grown)
		return
	var where: Transform2D = Transform2D(0.0, Vector2.ONE * grown, 0.0, place)
	match icon:
		Icon.HEAVY:
			ComboStrip.draw_blow(canvas, AttackBook.Kind.OVERHEAD, place + HEAVY_APART * grown, grown * HEAVY_SIZE)
			ComboStrip.draw_blow(canvas, AttackBook.Kind.UNDERHAND, place - HEAVY_APART * grown, grown * HEAVY_SIZE)
		Icon.BLOCK:
			where = where.scaled_local(Vector2.ONE * SHIELD_SIZE)
			_draw(canvas, where, SHIELD, SHIELD_SHADE, STEEL, STEEL_SHADE)
		Icon.KICK:
			_draw(canvas, where, BOOT, BOOT_SHADE, LEATHER, LEATHER_SHADE)
		Icon.JUMP:
			for y: float in [9.0, -7.0]:
				_draw(canvas, where.translated_local(Vector2(0.0, y)), CHEVRON, CHEVRON_SHADE, BONE, BONE_SHADE)
		Icon.DASH:
			for x: float in [-9.0, 7.0]:
				var turned: Transform2D = where.translated_local(Vector2(x, 0.0)).rotated_local(PI * 0.5)
				_draw(canvas, turned, CHEVRON, CHEVRON_SHADE, BONE, BONE_SHADE)
		Icon.ROLL:
			_draw_roll(canvas, where, grown)
		Icon.LOCK:
			var size: Vector2 = Vector2.ONE * RING_SIZE * grown
			var frame: Vector2 = Vector2.ONE * ReachCursor.FRAME
			canvas.draw_texture_rect_region(RING, Rect2(place - size * 0.5, size), Rect2(Vector2.ZERO, frame), BONE)
		Icon.PAUSE:
			for x: float in [-9.0, 9.0]:
				_draw(canvas, where.translated_local(Vector2(x, 0.0)), BAR, BAR_SHADE, BONE, BONE_SHADE)


## Draws an arrow that goes around.
static func _draw_roll(canvas: CanvasItem, where: Transform2D, grown: float) -> void:
	var middle: Vector2 = where.origin
	var radius: float = ROLL_RADIUS * grown
	var end: Vector2 = Vector2.from_angle(ROLL_FROM)
	var tip: Transform2D = where.translated_local(end * ROLL_RADIUS).rotated_local(ROLL_FROM - PI * 0.5)
	canvas.draw_arc(middle, radius, ROLL_FROM, ROLL_TO, 28, Ink.BLACK, 13.0 * grown, true)
	_draw(canvas, tip, ROLL_TIP, [Vector2(-5, 0), Vector2(12, 0), Vector2(-5, 13)], BONE, BONE_SHADE)
	canvas.draw_arc(middle, radius, ROLL_FROM + 0.12, ROLL_TO - 0.12, 28, BONE, 7.0 * grown, true)


static func _draw(
	canvas: CanvasItem, where: Transform2D, shape: PackedVector2Array, shade: PackedVector2Array,
	light: Color, dark: Color
) -> void:
	var whole: PackedVector2Array = where * shape
	var width: float = INK * where.get_scale().x
	canvas.draw_polyline(whole + PackedVector2Array([whole[0], whole[1]]), Ink.BLACK, width, true)
	canvas.draw_colored_polygon(whole, light)
	canvas.draw_colored_polygon(where * shade, dark)
