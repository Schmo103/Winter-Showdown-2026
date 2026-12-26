extends SceneTree
## Draws the skeletons of [SuddenDeath] and saves them in [code]sudden_death/looks[/code]:
## [codeblock]godot --headless --path . -s sudden_death/tools/draw_skeletons.gd[/codeblock]
##
## They are put together from the addon's kits, such as its skull and its ribs. It has no bare bones for arms and
## legs, so those are drawn here. Running this again overwrites changes made in the designer.

const FOLDER: String = "res://sudden_death/looks/%s.tres"
const PLAIN: String = "res://addons/character_designer/presets/hero/hero.tres"
const KITS: String = "res://addons/character_designer/presets/kits/%s.tres"
const NOTHING_ON: Array[String] = [
	"hair/hero_none", "beard/hero_none", "face/hero_none", "horns/hero_none", "shoulders/hero_none",
	"waist/hero_none", "back/hero_none", "scarf/none", "companion/hero_none", "tail/hero_none",
	"wings/hero_none", "shield/hero_none", "torso/hero_ribcage",
]
## What each of them wears over the bones.
const LOOKS: Dictionary[String, Array] = {
	"risen_sword": ["weapon/hero_sword", "waist/hero_rope_belt"],
	"risen_axe": ["weapon/hero_axe", "hair/hero_ragged_cowl"],
	"guard_mace": ["weapon/hero_mace", "shield/hero_round_shield", "hair/hero_helm", "waist/hero_skull_belt"],
	"guard_spear": ["weapon/hero_spear", "hair/hero_horned_helm", "shoulders/hero_shoulder_guard"],
	"king_greatsword": [
		"weapon/hero_greatsword", "horns/hero_crown", "shoulders/hero_spiked_pauldrons", "waist/hero_skull_belt",
	],
	"king_scythe": ["weapon/hero_scythe", "horns/hero_ram", "shoulders/hero_torn_shroud"],
}
const NAMES: Dictionary[String, String] = {
	"risen_sword": "Risen", "risen_axe": "Risen", "guard_mace": "Bone guard", "guard_spear": "Bone guard",
	"king_greatsword": "Bone king", "king_scythe": "Bone king",
}
## Old bones, and metal that lay in the ground with them. Each gets its shade and light.
const COLORS: Dictionary[StringName, Color] = {
	&"old_bone": Color(0.80, 0.75, 0.63), &"steel": Color(0.46, 0.44, 0.43), &"iron": Color(0.31, 0.29, 0.3),
	&"gold": Color(0.60, 0.42, 0.17), &"leather": Color(0.29, 0.2, 0.15), &"mantle": Color(0.33, 0.12, 0.13),
	&"coat": Color(0.24, 0.19, 0.2), &"wood": Color(0.3, 0.21, 0.15), &"wrap": Color(0.44, 0.38, 0.31),
	&"ember": Color(1.0, 0.28, 0.12),
}


func _initialize() -> void:
	for id: String in LOOKS:
		var look: CharacterDefinition = (load(PLAIN) as CharacterDefinition).duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
		look.display_name = NAMES[id]
		for kit: String in NOTHING_ON + LOOKS[id]:
			(load(KITS % kit) as PartKit).put_on(look)
		_take_off(look, [&"arms", &"legs", &"head"])
		_draw_skull(look)
		_draw_limbs(look)
		_rename_bone(look)
		_dye(look)
		_check_colors(look, id)
		var error: Error = ResourceSaver.save(look, FOLDER % id)
		if error != OK:
			push_error("Could not save %s: %s" % [id, error_string(error)])
	quit()


func _take_off(look: CharacterDefinition, groups: Array[StringName]) -> void:
	look.parts = look.parts.filter(func(part: BodyPart) -> bool: return not part.group in groups)


## The addon's skull has a black face, which is lost at the size it is seen in a fight. This one has a bony one, with
## big holes for the eyes.
func _draw_skull(look: CharacterDefinition) -> void:
	_add(look, "Neck bones", "head", &"head", 13, 0.3, PackedVector2Array([
		Vector2(-2.6, -4.0), Vector2(0.4, -4.0), Vector2(0.9, -1.0), Vector2(1.4, 3.4), Vector2(-1.6, 3.6),
		Vector2(-2.0, 0.0),
	]), [
		_crease([Vector2(1.2, -1.2), Vector2(-2.2, -0.8)]), _crease([Vector2(1.5, 1.2), Vector2(-2.0, 1.6)]),
	])
	_add(look, "Jaw", "head", &"head", 17, 0.0, PackedVector2Array([
		Vector2(-2.4, -6.4), Vector2(-0.6, -5.2), Vector2(4.6, -4.6), Vector2(5.0, -2.2), Vector2(4.2, -0.2),
		Vector2(1.6, 0.3), Vector2(-0.9, -1.4), Vector2(-2.4, -3.6),
	]))
	_add(look, "Skull", "head", &"head", 18, 0.0, PackedVector2Array([
		Vector2(-4.6, -9.6), Vector2(-4.5, -12.0), Vector2(-3.0, -14.2), Vector2(-0.4, -15.4), Vector2(2.6, -15.2),
		Vector2(4.8, -13.6), Vector2(5.5, -11.4), Vector2(5.2, -9.6), Vector2(5.7, -7.6), Vector2(5.0, -6.6),
		Vector2(5.2, -4.4), Vector2(3.4, -3.8), Vector2(0.4, -3.9), Vector2(-0.4, -5.6), Vector2(-2.6, -6.2),
		Vector2(-4.2, -7.6),
	]), [
		_hole([Vector2(-1.2, -10.6), Vector2(0.6, -11.3), Vector2(2.5, -10.5), Vector2(2.4, -8.3),
			Vector2(0.7, -7.3), Vector2(-1.0, -8.1)]),
		_hole([Vector2(3.6, -10.5), Vector2(5.2, -11.2), Vector2(5.9, -9.6), Vector2(5.2, -7.9), Vector2(3.8, -8.3)]),
		_hole([Vector2(3.1, -8.0), Vector2(4.1, -6.3), Vector2(2.5, -6.2)]),
	])
	# The gaps between the teeth lie flat on the skull, or its shadow would hide the teeth.
	_add(look, "Mouth", "head", &"head", 19, 0.0, PackedVector2Array([
		Vector2(1.0, -3.4), Vector2(5.2, -3.5), Vector2(5.2, -3.1), Vector2(1.0, -2.9),
	]))
	for gap: int in 3:
		var middle: float = 1.7 + gap * 1.35
		_add(look, "Gap", "head", &"head", 19, 0.0, PackedVector2Array([
			Vector2(middle - 0.22, -5.3), Vector2(middle + 0.22, -5.3), Vector2(middle + 0.15, -2.3),
			Vector2(middle - 0.25, -2.3),
		]))
	_add(look, "Near eye", "eye", &"head", 20, 0.0, _knob(Vector2(-2.3, -1.0), Vector2(0.62, 0.62)))
	_add(look, "Far eye", "eye", &"head", 20, 0.0, _knob(Vector2(1.8, -1.2), Vector2(0.5, 0.62)))
	for part: BodyPart in look.parts.slice(-6):
		part.flush = true
		(part as ShapePart).color_slot = &"deep"
	for part: BodyPart in look.parts.slice(-2):
		(part as ShapePart).color_slot = &"ember"


func _draw_limbs(look: CharacterDefinition) -> void:
	for side: String in ["back", "front"]:
		var is_far: bool = side == "back"
		var dark: float = 0.4 if is_far else 0.0
		var leg: int = -6 if is_far else -2
		var arm: int = -7 if is_far else 8
		var hand: int = -5 if is_far else 25
		_add(look, "Thigh bone", "thigh_" + side, &"legs", leg, dark, _bone(24.5, 1.7, 3.3, 3.5), [
			_crease([Vector2(-0.9, 5), Vector2(-0.6, 12), Vector2(-0.9, 18)]),
		])
		_add(look, "Calf bone", "shin_" + side, &"legs", leg, dark, _rod(Vector2(-2.4, 2), Vector2(-1.5, 20.5), 0.8))
		_add(look, "Shin bone", "shin_" + side, &"legs", leg + 1, dark, _bone(22.5, 1.55, 3.3, 2.4), [
			_crease([Vector2(0.7, 5), Vector2(0.9, 11), Vector2(0.5, 17)]),
		])
		_add(look, "Knee cap", "shin_" + side, &"legs", leg + 2, dark, _knob(Vector2(1.7, -0.4), Vector2(2.3, 2.7)))
		_add(look, "Foot bones", "foot_" + side, &"legs", leg + 2, dark, PackedVector2Array([
			Vector2(-3.6, -2.2), Vector2(-0.6, -3.4), Vector2(2.6, -2.6), Vector2(6.4, -0.6), Vector2(11.4, 1.0),
			Vector2(12.6, 2.6), Vector2(9.4, 2.9), Vector2(3.6, 2.3), Vector2(-1.0, 2.9), Vector2(-3.9, 2.8),
		]), [
			_crease([Vector2(12.4, 1.9), Vector2(8.0, 0.6), Vector2(3.0, -1.0)]),
			_crease([Vector2(9.6, 2.9), Vector2(6.0, 1.8), Vector2(2.0, 0.6)]),
			_crease([Vector2(-1.4, -2.8), Vector2(-1.0, 0.0), Vector2(-2.0, 2.4)]),
		])
		_add(look, "Upper arm bone", "upper_arm_" + side, &"arms", arm, dark, _bone(17.0, 1.35, 2.9, 2.4), [
			_crease([Vector2(-0.6, 4), Vector2(-0.4, 9), Vector2(-0.6, 13)]),
		])
		_add(look, "Forearm bones", "forearm_" + side, &"arms", hand, dark, _rod(Vector2(-1.7, 0.5), Vector2(-1.1, 12.8), 0.95))
		_add(look, "Forearm bone", "forearm_" + side, &"arms", hand, dark, _rod(Vector2(1.5, 0.2), Vector2(1.0, 13.0), 1.1))
		_add(look, "Hand bones", "forearm_" + side, &"arms", hand + 1, dark, PackedVector2Array([
			Vector2(-1.7, 12.4), Vector2(1.7, 12.6), Vector2(3.0, 14.8), Vector2(3.2, 17.6), Vector2(1.5, 19.4),
			Vector2(-0.8, 19.3), Vector2(-2.7, 17.6), Vector2(-2.7, 14.6),
		]), [
			_crease([Vector2(3.4, 14.5), Vector2(0.6, 14.2), Vector2(-1.6, 14.6)]),
			_crease([Vector2(3.6, 16.2), Vector2(0.6, 15.9), Vector2(-1.8, 16.2)]),
			_crease([Vector2(3.0, 17.9), Vector2(0.6, 17.6), Vector2(-1.4, 17.8)]),
		])


## Returns a bone that hangs from its joint: [param length] long, and how thick it is in the middle and at its ends.
func _bone(length: float, shaft: float, top: float, foot: float) -> PackedVector2Array:
	var half: float = length * 0.5
	return PackedVector2Array([
		Vector2(-top, -1.0), Vector2(-top * 0.55, -2.7), Vector2(0.0, -1.7), Vector2(top * 0.6, -2.5),
		Vector2(top, -0.6), Vector2(top * 0.7, 1.9), Vector2(shaft, 4.6), Vector2(shaft * 0.85, half),
		Vector2(shaft, length - 5.0), Vector2(foot * 0.8, length - 2.0), Vector2(foot, length + 0.4),
		Vector2(foot * 0.5, length + 1.9), Vector2(0.0, length + 0.9), Vector2(-foot * 0.5, length + 1.9),
		Vector2(-foot, length + 0.2), Vector2(-foot * 0.8, length - 2.2), Vector2(-shaft, length - 5.4),
		Vector2(-shaft * 0.85, half), Vector2(-shaft, 4.8), Vector2(-top * 0.8, 1.7),
	])


func _rod(from: Vector2, to: Vector2, thick: float) -> PackedVector2Array:
	var beside: Vector2 = from.direction_to(to).orthogonal() * thick
	var middle: Vector2 = (from + to) * 0.5
	return PackedVector2Array([
		from - beside * 1.5, middle - beside * 0.8, to - beside * 1.5, to + beside * 1.5, middle + beside * 0.8,
		from + beside * 1.5,
	])


func _knob(middle: Vector2, size: Vector2) -> PackedVector2Array:
	var outline: PackedVector2Array = []
	for step: int in 7:
		outline.append(middle + Vector2.from_angle(TAU * step / 7.0) * size)
	return outline


func _hole(points: PackedVector2Array) -> PartDetail:
	var hole: PartDetail = PartDetail.new()
	hole.resource_name = "Hole"
	hole.points = points
	hole.color_slot = &"deep"
	hole.smoothing = 1
	return hole


func _crease(points: PackedVector2Array) -> PartDetail:
	var line: PartDetail = PartDetail.new()
	line.resource_name = "Crack"
	line.points = points
	line.color_slot = &"deep"
	line.line_width = 1.25
	line.taper_start = 0.25
	line.taper_end = 0.5
	return line


func _add(
	look: CharacterDefinition, title: String, bone: String, group: StringName, z: int, dark: float,
	outline: PackedVector2Array, marks: Array[PartDetail] = []
) -> void:
	var part: ShapePart = ShapePart.new()
	part.resource_name = title
	part.bone_name = bone
	part.group = group
	part.z_index = z
	part.hidden_in_shadow = dark
	part.color_slot = &"old_bone"
	part.smoothing = 2
	part.outline_width = 0.7
	part.outline_variation = 0.6
	part.points = outline
	part.details = marks
	var parts: Array[BodyPart] = look.parts.duplicate()
	parts.append(part)
	look.parts = parts


## Bone is armor on everyone else, see [member CombatRules.materials]. These have nothing under it.
func _rename_bone(look: CharacterDefinition) -> void:
	for part: BodyPart in look.parts:
		if not part is FilledPart or part.group in [&"weapon", &"shield", &"horns", &"hair", &"shoulders"]:
			continue
		for slot: String in ["color_slot", "shade_slot", "shadow_slot", "light_slot"]:
			part.set(slot, _old(part.get(slot)))
		for detail: PartDetail in (part as FilledPart).details:
			detail.color_slot = _old(detail.color_slot)


func _old(slot: StringName) -> StringName:
	return StringName("old_" + slot) if slot.begins_with("bone") else slot


func _dye(look: CharacterDefinition) -> void:
	var colors: Dictionary[StringName, Color] = look.palette.colors.duplicate()
	var dyes: Dictionary[StringName, Color] = COLORS.duplicate()
	dyes[&"bone"] = COLORS[&"old_bone"]
	for slot: StringName in dyes:
		var color: Color = dyes[slot]
		colors[slot] = color
		colors[StringName(slot + "_shade")] = color.lerp(Color(0.05, 0.05, 0.13), 0.5)
		colors[StringName(slot + "_light")] = color.lerp(Color(0.95, 0.9, 0.78), 0.35)
	look.palette.colors = colors


func _check_colors(look: CharacterDefinition, id: String) -> void:
	for part: BodyPart in look.parts:
		if part is FilledPart:
			for slot: StringName in (part as FilledPart).get_slots():
				if not look.palette.colors.has(slot):
					push_error("%s has no color %s" % [id, slot])
