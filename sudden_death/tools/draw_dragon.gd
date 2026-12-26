extends SceneTree
## Draws the dragons of sudden death: godot --headless --path . -s sudden_death/tools/draw_dragon.gd
##
## The body is drawn here. The face and the wings come from the kits of the addon, made bigger.

const START: String = "res://characters/ash_drake.tres"
const FACE: String = "res://addons/character_designer/presets/kits/head/hero_drake.tres"
const WINGS: String = "res://addons/character_designer/presets/kits/wings/hero_bat.tres"
const SAVE: String = "res://sudden_death/looks/%s.tres"
const FACE_SIZE: float = 1.45
const WING_SIZE: float = 1.45
## Its middle is this far above the ground when it stands there.
const STANDS_AT: Vector2 = Vector2(0, -33)
const FAR_DARK: float = 0.38

const LOOKS: Dictionary[String, Dictionary] = {
	"dragon_ash": {
		&"scale": Color(0.36, 0.37, 0.4), &"belly": Color(0.62, 0.54, 0.44), &"membrane": Color(0.5, 0.13, 0.12),
		&"horn": Color(0.27, 0.25, 0.28), &"bone": Color(0.76, 0.69, 0.55),
	},
	"dragon_blood": {
		&"scale": Color(0.46, 0.13, 0.12), &"belly": Color(0.7, 0.5, 0.33), &"membrane": Color(0.24, 0.18, 0.25),
		&"horn": Color(0.18, 0.15, 0.18), &"bone": Color(0.82, 0.74, 0.58),
	},
}

## Middle of the dragon from the head to the end of the tail, and how thick it is there.
const MIDDLE: PackedVector2Array = [
	Vector2(35, -34), Vector2(33.5, -29), Vector2(31, -21), Vector2(26, -13), Vector2(18, -6), Vector2(8, -1),
	Vector2(-4, 0), Vector2(-16, 0), Vector2(-28, 3), Vector2(-40, 6), Vector2(-52, 7), Vector2(-64, 5),
	Vector2(-75, 1), Vector2(-84, -5),
]
const THICK: Array[float] = [4.4, 5.2, 6.0, 7.6, 10.2, 12.0, 10.4, 8.6, 6.6, 5.0, 3.7, 2.6, 1.6, 0.5]
const STEPS: int = 4

var _look: CharacterDefinition
var _parts: Array[BodyPart] = []
var _bones: Array[BoneDefinition] = []
var _line: PackedVector2Array = []
var _half: PackedFloat32Array = []


func _initialize() -> void:
	_measure()
	for id: String in LOOKS:
		_look = CharacterDefinition.new()
		_look.resource_name = id
		_parts.clear()
		_bones.clear()
		_build_bones()
		_draw_body()
		for side: String in ["far", "near"]:
			_draw_leg(side)
			_draw_arm(side)
		_take_kit(load(WINGS) as PartKit, WING_SIZE)
		_draw_head()
		_finish(id)
	quit()


func _build_bones() -> void:
	_bone("body", "", STANDS_AT, Vector2(16, -4))
	_bone("hips", "body", Vector2(-3, 0), Vector2(-13, 0))
	_bone("neck_1", "body", Vector2(18, -6), Vector2(8, -7))
	_bone("neck_2", "neck_1", Vector2(8, -7), Vector2(5, -8))
	_bone("neck_3", "neck_2", Vector2(5, -8), Vector2(3, -10))
	_bone("head", "neck_3", Vector2(3, -10), Vector2(8, -8))
	_bone("jaw", "head", Vector2(-0.5, -3.6) * FACE_SIZE, Vector2(10, -2) * FACE_SIZE)
	var from: String = "hips"
	var at: Vector2 = Vector2(-13, 0)
	for index: int in 5:
		var tip: Vector2 = MIDDLE[8 + index] - MIDDLE[7 + index]
		_bone("tail_%d" % (index + 1), from, at, tip if index < 4 else Vector2(-20, -10))
		from = "tail_%d" % (index + 1)
		at = tip
	for side: String in ["near", "far"]:
		var beside: Vector2 = Vector2(5, -2) if side == "far" else Vector2.ZERO
		_bone("thigh_" + side, "hips", Vector2(-9, 4) + beside, Vector2(5, 12))
		_bone("shin_" + side, "thigh_" + side, Vector2(5, 12), Vector2(-7, 9))
		_bone("foot_" + side, "shin_" + side, Vector2(-7, 9), Vector2(7, 5))
		_bone("arm_" + side, "body", Vector2(14, 4) + beside, Vector2(-3, 10))
		_bone("fore_" + side, "arm_" + side, Vector2(-3, 10), Vector2(7, 7))
		_bone("hand_" + side, "fore_" + side, Vector2(7, 7), Vector2(4, 5))


## Returns the middle and the thickness between the points of [constant MIDDLE], rounded.
func _measure() -> void:
	for index: int in MIDDLE.size() - 1:
		var before: int = maxi(index - 1, 0)
		var after: int = mini(index + 2, MIDDLE.size() - 1)
		for step: int in STEPS:
			var share: float = float(step) / STEPS
			_line.append(MIDDLE[index].cubic_interpolate(MIDDLE[index + 1], MIDDLE[before], MIDDLE[after], share))
			_half.append(lerpf(THICK[index], THICK[index + 1], smoothstep(0.0, 1.0, share)))
	_line.append(MIDDLE[-1])
	_half.append(THICK[-1])


## Returns a point of the body: [param along] counts places from the head, [param out] goes from -1 at the back to
## 1 at the belly.
func _on_body(along: float, out: float) -> Vector2:
	var index: int = clampi(int(along), 0, _line.size() - 2)
	var share: float = along - index
	var way: Vector2 = (_line[index + 1] - _line[maxi(index - 1, 0)]).normalized()
	var half: float = lerpf(_half[index], _half[index + 1], share)
	return _line[index].lerp(_line[index + 1], share) + way.orthogonal() * half * out


func _band(from: float, to: float, upper: float, lower: float) -> PackedVector2Array:
	var points: PackedVector2Array = []
	var along: float = from
	while along <= to:
		points.append(_on_body(along, upper))
		along += 1.0
	along = to
	while along >= from:
		points.append(_on_body(along, lower))
		along -= 1.0
	return points


func _draw_body() -> void:
	var last: float = _line.size() - 1.0
	var all: Array[StringName] = [
		&"hips", &"neck_1", &"neck_2", &"neck_3", &"tail_1", &"tail_2", &"tail_3", &"tail_4", &"tail_5",
	]
	var spikes: PackedVector2Array = []
	for index: int in 23:
		var along: float = 2.0 + index * 2.1
		var high: float = lerpf(1.55, 2.6, clampf((along - 26.0) / 22.0, 0.0, 1.0))
		if along > 14.0 and along < 26.0:
			high = 1.42
		spikes.append(_on_body(along, -0.7))
		spikes.append(_on_body(minf(along + 1.9, last), -high))
	for index: int in 12:
		spikes.append(_on_body(last - index * 4.0, 0.0))
	var back: BendPart = _bend("Back spikes", "body", all, -3, &"bone", spikes)
	back.smoothing = 0

	var fin: PackedVector2Array = [
		Vector2(-7, -3.6), Vector2(-11.5, -10.5), Vector2(-13.5, -17.5), Vector2(-20, -13.5), Vector2(-31, -17.5),
		Vector2(-23.5, -7.5), Vector2(-24, 0.5), Vector2(-16.5, -1.8), Vector2(-9.5, -1.6),
	]
	_shape("Tail blade", "tail_5", 1, &"horn", fin, [
		_stroke([Vector2(-8, -3), Vector2(-17, -8.5), Vector2(-27, -15)], &"deep", 1.0),
		_stroke([Vector2(-12, -5), Vector2(-14, -13)], &"deep", 0.8),
		_stroke([Vector2(-13, -4.6), Vector2(-20.5, -2.5)], &"deep", 0.8),
	]).smoothing = 0

	var marks: Array[PartDetail] = [
		_area(_band(0, last - 2, 0.15, 1.05), &"scale_shade"),
		_area(_band(2, 14, -0.92, -0.45), &"scale_light", 0.75),
		_area(_band(17, 29, -0.95, -0.5), &"scale_light", 0.7),
		_area(_band(31, 42, -0.9, -0.35), &"scale_light", 0.55),
		_area(_band(0, 38, 0.5, 1.1), &"belly"),
		_area(_band(0, 38, 0.82, 1.1), &"belly_shade"),
		_stroke(_band(0, 38, 0.5, 0.5).slice(0, 38), &"deep", 0.9),
	]
	for index: int in 22:
		var along: float = 0.8 + index * 1.7
		marks.append(_stroke([
			_on_body(along, 0.5), _on_body(along + 0.35, 0.8), _on_body(along + 0.1, 1.05),
		], &"deep", 1.0))
	for row: int in 3:
		for index: int in 21:
			var along: float = 1.4 + index * 2.05 + (row % 2) * 1.0
			var out: float = -0.62 + row * 0.38
			var size: float = clampf(_half[int(along)] / 9.0, 0.4, 1.1)
			var at: Vector2 = _on_body(along, out)
			var way: Vector2 = (_on_body(along + 1.0, out) - at).normalized()
			_scale_mark(marks, at, way, size)
	# Muscles of the shoulder and the haunch.
	marks.append(_stroke([_on_body(15, -0.4), _on_body(16.6, 0.0), _on_body(16.8, 0.45)], &"deep", 1.1))
	marks.append(_stroke([_on_body(26, -0.5), _on_body(24.6, -0.1), _on_body(24.8, 0.4)], &"deep", 1.0))
	var outline: PackedVector2Array = _band(0, last, -1.0, 1.0)
	_bend("Body", "body", all, 0, &"scale", outline, marks)


func _scale_mark(marks: Array[PartDetail], at: Vector2, way: Vector2, size: float) -> void:
	var side: Vector2 = way.orthogonal()
	marks.append(_stroke([
		at - side * 2.0 * size, at + (way * 1.7 - side * 0.8) * size, at + (way * 1.7 + side * 0.8) * size,
		at + side * 2.0 * size,
	], &"deep", 0.85))
	marks.append(_stroke([
		at + (-way * 0.9 - side * 1.3) * size, at + way * 0.55 * size, at + (-way * 0.9 + side * 1.3) * size,
	], &"scale_light", 0.6))


func _draw_leg(side: String) -> void:
	var z: int = 4 if side == "near" else -8
	_shape("Shin", "shin_" + side, z, &"scale", _limb(Vector2(0.6, -1.5), Vector2(-6.6, 8.6), 3.8, 2.2), [
		_stroke([Vector2(2.2, 1.5), Vector2(-1.6, 6), Vector2(-4.6, 9)], &"scale_light", 0.9),
	])
	_claw_foot("foot_" + side, z + 1, 1.0)
	var thigh: PackedVector2Array = _limb(Vector2(-1.0, -1.0), Vector2(4.8, 11.6), 7.4, 3.7)
	var marks: Array[PartDetail] = [
		_area([Vector2(-8, -2), Vector2(-3, 1), Vector2(-1, 8), Vector2(3, 15), Vector2(-3, 13), Vector2(-9, 5)],
			&"scale_shade"),
		_area([Vector2(0, -6), Vector2(5, -3), Vector2(6, 3), Vector2(3, 1), Vector2(1, -3)], &"scale_light", 0.75),
	]
	for at: Vector2 in [Vector2(-3, -3), Vector2(0.6, 0.6), Vector2(-2.6, 3.4), Vector2(3.0, 4.6), Vector2(1.0, 8.0)]:
		_scale_mark(marks, at, Vector2(0.35, 0.94), 0.75)
	_shape("Thigh", "thigh_" + side, z + 2, &"scale", thigh, marks)


func _draw_arm(side: String) -> void:
	var z: int = 6 if side == "near" else -6
	_shape("Forearm", "fore_" + side, z, &"scale", _limb(Vector2(-0.6, -0.8), Vector2(6.6, 6.6), 3.3, 2.1), [
		_stroke([Vector2(0.6, -2), Vector2(3.8, 2), Vector2(7, 5.4)], &"scale_light", 0.9),
	])
	_claw_foot("hand_" + side, z + 1, 0.85)
	var marks: Array[PartDetail] = [
		_area([Vector2(-5, -1), Vector2(-3, 3), Vector2(-3, 12), Vector2(-7, 10), Vector2(-7, 2)], &"scale_shade"),
		_area([Vector2(1, -5), Vector2(4, -3), Vector2(3, 3), Vector2(1.4, 1)], &"scale_light", 0.75),
	]
	for at: Vector2 in [Vector2(-1.6, -1.4), Vector2(1.0, 1.4), Vector2(-2.2, 4.0), Vector2(-1.8, 7.6)]:
		_scale_mark(marks, at, Vector2(-0.25, 0.96), 0.65)
	_shape("Upper arm", "arm_" + side, z + 2, &"scale", _limb(Vector2(-0.4, -0.8), Vector2(-3, 9.8), 5.6, 3.2), marks)


## Three toes with claws, reaching forward and down from the ankle.
func _claw_foot(bone: String, z: int, size: float) -> void:
	for toe: int in 3:
		var way: Vector2 = Vector2.from_angle(deg_to_rad(12.0 + toe * 26.0))
		var side: Vector2 = way.orthogonal()
		var claw: PackedVector2Array = [
			way * 6.0 - side * 1.3, way * 9.0 - side * 1.6, way * 13.2 + side * 1.6, way * 9.2 + side * 0.9,
			way * 6.2 + side * 1.2,
		]
		_shape("Claw", bone, z, &"bone", _sized(claw, size))
		_shape("Toe", bone, z, &"scale", _sized(_limb(Vector2.ZERO, way * 6.4, 2.5, 1.7), size))


func _draw_head() -> void:
	var kit: PartKit = load(FACE) as PartKit
	var hinge: Vector2 = Vector2(-0.5, -3.6) * FACE_SIZE
	_shape("Throat", "jaw", 1, &"blood", _moved(_sized([
		Vector2(-0.6, -6.6), Vector2(3.4, -6.4), Vector2(6.4, -5.8), Vector2(4.6, -4.4), Vector2(1.0, -3.2),
	], FACE_SIZE), -hinge))
	for part: BodyPart in kit.parts:
		if part.resource_name == "Neck":
			continue
		var copy: ShapePart = _enlarge(part as ShapePart, FACE_SIZE)
		if part.resource_name == "Lower jaw":
			copy.bone_name = &"jaw"
			_shift(copy, -hinge)
			copy.z_index = 2
		elif part.resource_name == "Frill":
			copy.z_index = -1
		elif part.bone_name == &"eye":
			copy.bone_name = &"head"
			_shift(copy, (load(START) as CharacterDefinition).rig.find_bone(&"eye").rest_position * FACE_SIZE)
			copy.z_index = 4
		else:
			copy.z_index = 3
		_parts.append(copy)
		if part.resource_name == "Brow horn":
			copy.z_index = 6
	for side: int in 2:
		var horn: PackedVector2Array = [
			Vector2(-2.6, -16.5), Vector2(-7.0, -20.5), Vector2(-14.0, -22.0), Vector2(-22.5, -19.0),
			Vector2(-15.0, -18.2), Vector2(-9.0, -15.4), Vector2(-5.4, -11.6),
		]
		_shape("Horn", "head", 5 if side == 0 else -2, &"horn", _moved(horn, Vector2(3.5, -1.5) * side), [
			_stroke([Vector2(-6, -18), Vector2(-7.4, -14.6)], &"deep", 0.9),
			_stroke([Vector2(-9, -20), Vector2(-10, -16.4)], &"deep", 0.9),
			_stroke([Vector2(-12.4, -20.8), Vector2(-13, -18)], &"deep", 0.8),
		], FAR_DARK * side)


func _take_kit(kit: PartKit, size: float) -> void:
	for bone: BoneDefinition in kit.bones:
		var copy: BoneDefinition = bone.duplicate() as BoneDefinition
		copy.rest_position *= size
		copy.tip *= size
		if copy.name.ends_with("_1"):
			copy.parent_name = &"body"
			copy.rest_position = Vector2(9, -8) if copy.name.contains("near") else Vector2(14, -7)
		_bones.append(copy)
	for part: BodyPart in kit.parts:
		var copy: ShapePart = _enlarge(part as ShapePart, size)
		if part.bone_name.contains("near"):
			copy.z_index += 26
		else:
			copy.hidden_in_shadow = FAR_DARK
		_parts.append(copy)


func _enlarge(part: ShapePart, size: float) -> ShapePart:
	var copy: ShapePart = part.duplicate() as ShapePart
	copy.points = _sized(part.points, size)
	copy.offset *= size
	var marks: Array[PartDetail] = []
	for detail: PartDetail in part.details:
		var mark: PartDetail = detail.duplicate() as PartDetail
		mark.points = _sized(detail.points, size)
		mark.line_width *= size
		marks.append(mark)
	copy.details = marks
	return copy


func _shift(part: ShapePart, by: Vector2) -> void:
	part.points = _moved(part.points, by)
	for detail: PartDetail in part.details:
		detail.points = _moved(detail.points, by)


func _sized(points: PackedVector2Array, size: float) -> PackedVector2Array:
	return Transform2D.IDENTITY.scaled(Vector2(size, size)) * points


func _moved(points: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	return Transform2D(0.0, by) * points


## Returns a limb that is [param start] thick at its joint and [param end] at the next one.
func _limb(from: Vector2, to: Vector2, start: float, end: float) -> PackedVector2Array:
	var way: Vector2 = from.direction_to(to)
	var side: Vector2 = way.orthogonal()
	var half: Vector2 = from.lerp(to, 0.5)
	return PackedVector2Array([
		from - way * start * 0.8, from - side * start * 0.85, from.lerp(half, 0.5) - side * start,
		half - side * lerpf(start, end, 0.55), to - side * end, to + way * end * 0.8, to + side * end,
		half + side * lerpf(start, end, 0.55), from.lerp(half, 0.5) + side * start, from + side * start * 0.85,
	])


func _bone(id: String, parent: String, at: Vector2, tip: Vector2) -> void:
	var bone: BoneDefinition = BoneDefinition.new()
	bone.name = id
	bone.parent_name = parent
	bone.rest_position = at
	bone.tip = tip
	_bones.append(bone)


func _shape(
	title: String, bone: String, z: int, slot: StringName, outline: PackedVector2Array,
	marks: Array[PartDetail] = [], dark: float = 0.0
) -> ShapePart:
	var part: ShapePart = ShapePart.new()
	part.hidden_in_shadow = maxf(dark, FAR_DARK if bone.ends_with("far") else 0.0)
	return _ready_part(part, title, bone, z, slot, outline, marks) as ShapePart


func _bend(
	title: String, bone: String, others: Array[StringName], z: int, slot: StringName, outline: PackedVector2Array,
	marks: Array[PartDetail] = []
) -> BendPart:
	var part: BendPart = BendPart.new()
	part.bend_bones = others
	part.bend_softness = 7.0
	return _ready_part(part, title, bone, z, slot, outline, marks) as BendPart


func _ready_part(
	part: ShapePart, title: String, bone: String, z: int, slot: StringName, outline: PackedVector2Array,
	marks: Array[PartDetail]
) -> ShapePart:
	part.resource_name = title
	part.bone_name = bone
	part.z_index = z
	part.color_slot = slot
	part.shade_slot = slot + "_shade"
	part.shadow_slot = slot + "_shade"
	part.shadow_size = 1.4
	part.light_slot = slot + "_light"
	part.light_size = 0.6
	part.shade_direction = Vector2(-0.4, 0.8)
	part.shade_amount = 0.5
	part.smoothing = 2
	part.outline_width = 0.9
	part.outline_variation = 0.6
	part.points = outline
	part.details = marks
	_parts.append(part)
	return part


func _area(points: PackedVector2Array, slot: StringName, opacity: float = 1.0) -> PartDetail:
	var mark: PartDetail = PartDetail.new()
	mark.resource_name = "Patch"
	mark.points = points
	mark.color_slot = slot
	mark.opacity = opacity
	mark.smoothing = 1
	return mark


func _stroke(points: PackedVector2Array, slot: StringName, width: float) -> PartDetail:
	var mark: PartDetail = PartDetail.new()
	mark.resource_name = "Line"
	mark.points = points
	mark.color_slot = slot
	mark.line_width = width
	mark.taper_start = 0.3
	mark.taper_end = 0.4
	return mark


func _finish(id: String) -> void:
	var start: CharacterDefinition = load(START) as CharacterDefinition
	_look.style = start.style
	_look.palette = start.palette.duplicate() as Palette
	_look.palette.colors = _dye(start.palette.colors.duplicate(), LOOKS[id])
	_look.rig = RigDefinition.new()
	_look.rig.body = &"dragon"
	_look.rig.bones = _bones.duplicate()
	_look.motion_set = MotionSet.new()
	# It turns around in its own way, see DragonTurn.
	_look.motion_set.turn_time = 0.0
	_look.own_layers = [DragonFlightLayer.new()] as Array[MotionLayer]
	_look.parts = _parts.duplicate()
	for part: BodyPart in _look.parts:
		for slot: StringName in (part as FilledPart).get_slots():
			if not _look.palette.colors.has(slot):
				push_error("%s has no color %s" % [id, slot])
	for problem: String in _look.rig.validate():
		push_error(problem)
	var failed: Error = ResourceSaver.save(_look, SAVE % id)
	print(id, " parts ", _look.parts.size(), " bones ", _bones.size(), " saved ", failed == OK)


func _dye(colors: Dictionary[StringName, Color], dyes: Dictionary) -> Dictionary[StringName, Color]:
	var all: Dictionary = {&"blood": colors[&"blood"]}
	all.merge(dyes)
	for slot: StringName in all:
		var color: Color = all[slot]
		colors[slot] = color
		colors[StringName(slot + "_shade")] = color.lerp(Color(0.05, 0.05, 0.13), 0.55)
		colors[StringName(slot + "_light")] = color.lerp(Color(0.95, 0.88, 0.78), 0.3)
	return colors
