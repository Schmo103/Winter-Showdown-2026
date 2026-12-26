class_name CharacterRecipe
extends RefCounted
## What a player chose for a character: the look it starts from, the part kits that were swapped,
## the colors and the build.
##
## [method build] makes the [CharacterDefinition] to play. Only the choices are saved, which is a
## few hundred bytes of plain text instead of the whole drawing. Nothing in it can run code, so one
## that comes from someone else is safe to read.

const ProportionTool: GDScript = preload(
	"res://addons/character_designer/editor/tools/proportion_tool.gd"
)
const ColorRamp: GDScript = preload("res://addons/character_designer/editor/tools/color_ramp.gd")
const CharacterMixer: GDScript = preload(
	"res://addons/character_designer/editor/tools/character_mixer.gd"
)
const FORMAT: int = 1
## Where a character that was made up remembers which look it started from.
const LOOK: StringName = &"look"
const LONGEST_NAME: int = 24
## How far each proportion goes, from least to most. Narrower than in the addon's editor, because
## long arms and short legs win fights.
const BUILD_RANGES: Dictionary[StringName, Vector2] = CharacterMixer.BUILD_RANGES

var display_name: String = ""
## The character to start from, see [method KitShelf.get_looks].
var look: String = KitShelf.PLAIN_LOOK
## The id of the kit put on for each group. Groups that are not here stay as the look has them.
var kits: Dictionary[StringName, String] = {}
## The new color of each material. Its shade and light are worked out from it.
var colors: Dictionary[StringName, Color] = {}
## How big each group of [member BUILD_RANGES] is, where 1 is how it was drawn.
var build_factors: Dictionary[StringName, float] = {}


## Returns the character, ready to be played, or null if its look is missing. Kits that are missing
## are left out.
func build() -> CharacterDefinition:
	var source: CharacterDefinition = KitShelf.find_look(look)
	if source == null:
		return null
	var definition: CharacterDefinition = source.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
	# These may be files of their own, which must not change.
	definition.rig = source.rig.duplicate_deep(Resource.DEEP_DUPLICATE_ALL)
	definition.palette = source.palette.duplicate()
	definition.references = []
	definition.set_meta(LOOK, source.display_name)
	if display_name != "":
		definition.display_name = display_name
	var fit: Dictionary[StringName, float] = _find_fit(source.rig)
	for group: StringName in KitShelf.KitLibrary.sort_groups(kits.keys()):
		var kit: PartKit = KitShelf.find_kit(group, kits[group])
		if kit != null:
			_make_room(definition.rig, kit)
			_fitted(kit, fit).put_on(definition)
	for slot: StringName in colors:
		if definition.palette.colors.has(slot):
			definition.palette.colors = ColorRamp.recolored(
				definition.palette.colors, slot, colors[slot]
			)
	if not build_factors.is_empty():
		ProportionTool.apply(definition, ProportionTool.capture(definition), build_factors)
	return definition


## Returns the choices as values that can be written as JSON.
func to_data() -> Dictionary:
	var saved_colors: Dictionary[String, String] = {}
	for slot: StringName in colors:
		saved_colors[String(slot)] = colors[slot].to_html(false)
	return {
		"format": FORMAT,
		"name": display_name,
		"look": look,
		"kits": kits,
		"colors": saved_colors,
		"build": build_factors,
	}


## Returns the recipe in [param data], or null if it is none. What makes no sense in it is left out.
static func from_data(data: Variant) -> CharacterRecipe:
	if not data is Dictionary or not data.get("look") is String or not data.get("name") is String:
		return null
	var format: Variant = data.get("format")
	if not format is float and not format is int or int(format) > FORMAT:
		return null
	var recipe: CharacterRecipe = CharacterRecipe.new()
	recipe.display_name = clean_name(data["name"])
	recipe.look = data["look"]
	var saved_kits: Dictionary = _dictionary_in(data, "kits")
	for group: Variant in saved_kits:
		if saved_kits[group] is String:
			recipe.kits[StringName(str(group))] = saved_kits[group]
	var saved_colors: Dictionary = _dictionary_in(data, "colors")
	for slot: Variant in saved_colors:
		if saved_colors[slot] is String and Color.html_is_valid(saved_colors[slot]):
			recipe.colors[StringName(str(slot))] = Color(Color.html(saved_colors[slot]), 1.0)
	var saved_build: Dictionary = _dictionary_in(data, "build")
	for group: StringName in BUILD_RANGES:
		var factor: Variant = saved_build.get(String(group))
		if factor is float and is_finite(factor):
			recipe.build_factors[group] = clampf(
				factor, BUILD_RANGES[group].x, BUILD_RANGES[group].y
			)
	return recipe


## Returns [param text] as a name can be: on one line, without spaces around it and not too long.
static func clean_name(text: String) -> String:
	return text.strip_escapes().strip_edges().left(LONGEST_NAME).strip_edges()


## Returns a recipe for someone nobody has seen before, from kits, colors and proportions that go
## together.
static func make_up(dice: RandomNumberGenerator) -> CharacterRecipe:
	var recipe: CharacterRecipe = CharacterRecipe.new()
	var all: Dictionary[StringName, Array] = {}
	for group: StringName in KitShelf.get_groups():
		all[group] = KitShelf.get_kits(group).values()
	for kit: PartKit in CharacterMixer.pick_kits(all, [] as Array[StringName], dice):
		var id: Variant = KitShelf.get_kits(kit.group).find_key(kit)
		# The mixer makes a kit of its own for a group that stays empty.
		recipe.kits[kit.group] = id if id != null else KitShelf.find_empty_kit(kit.group)
	recipe.colors = _pick_colors(dice)
	for group: StringName in BUILD_RANGES:
		var reach: Vector2 = BUILD_RANGES[group]
		# Two throws make a body near 100% more likely than an extreme one.
		var share: float = (dice.randf() + dice.randf()) * 0.5
		recipe.build_factors[group] = lerpf(reach.x, reach.y, share)
	return recipe


static func _pick_colors(dice: RandomNumberGenerator) -> Dictionary[StringName, Color]:
	var picked: Dictionary[StringName, Color] = {}
	var schemes: Array[Palette] = get_schemes()
	if not schemes.is_empty():
		picked.assign(schemes[dice.randi_range(0, schemes.size() - 1)].colors)
	for slot: StringName in CharacterMixer.COLOR_CHOICES:
		var choices: Array = CharacterMixer.COLOR_CHOICES[slot]
		picked[slot] = choices[dice.randi_range(0, choices.size() - 1)]
	picked[&"beard"] = picked[&"hair"]
	return picked


## Returns the addon's color schemes for clothes, leather and metal.
static func get_schemes() -> Array[Palette]:
	var schemes: Array[Palette] = []
	for file: String in ResourceLoader.list_directory(CharacterMixer.SCHEME_FOLDER):
		var scheme: Palette = load(CharacterMixer.SCHEME_FOLDER + file) as Palette
		if scheme != null:
			schemes.append(scheme)
	return schemes


static func _dictionary_in(data: Dictionary, key: String) -> Dictionary:
	var value: Variant = data.get(key)
	return value if value is Dictionary else {}


## Takes the bones out of [param rig] that [param kit] brings itself. Some characters have the bone
## of their shield without a group, so the kit would add a second one.
static func _make_room(rig: RigDefinition, kit: PartKit) -> void:
	var brought: Array = kit.bones.map(func(bone: BoneDefinition) -> StringName: return bone.name)
	rig.bones = rig.bones.filter(
		func(bone: BoneDefinition) -> bool: return not brought.has(bone.name)
	)


## Returns how the bones of [param rig] differ from the body the kits are drawn for.
static func _find_fit(rig: RigDefinition) -> Dictionary[StringName, float]:
	var drawn: RigDefinition = KitShelf.find_look(KitShelf.PLAIN_LOOK).rig
	var arm: BoneDefinition = rig.find_bone(&"upper_arm_front")
	var thigh: BoneDefinition = rig.find_bone(&"thigh_front")
	var drawn_arm: BoneDefinition = drawn.find_bone(&"upper_arm_front")
	var drawn_thigh: BoneDefinition = drawn.find_bone(&"thigh_front")
	if arm == null or thigh == null:
		return {}
	return {
		ProportionTool.SHOULDERS: arm.rest_position.x / drawn_arm.rest_position.x,
		ProportionTool.TORSO: arm.rest_position.y / drawn_arm.rest_position.y,
		ProportionTool.ARMS: arm.tip.y / drawn_arm.tip.y,
		ProportionTool.HIPS: thigh.rest_position.x / drawn_thigh.rest_position.x,
		ProportionTool.LEGS: thigh.tip.y / drawn_thigh.tip.y,
	}


## Returns [param kit] reshaped by [param fit], so that a breastplate also sits right on a slim body.
static func _fitted(kit: PartKit, fit: Dictionary[StringName, float]) -> PartKit:
	var differs: Callable = func(factor: float) -> bool: return not is_equal_approx(factor, 1.0)
	if kit.parts.is_empty() or not fit.values().any(differs):
		return kit
	var drawn: CharacterDefinition = KitShelf.find_look(KitShelf.PLAIN_LOOK)
	var wearer: CharacterDefinition = CharacterDefinition.new()
	wearer.rig = drawn.rig.duplicate_deep(Resource.DEEP_DUPLICATE_ALL)
	wearer.palette = Palette.new()
	kit.put_on(wearer)
	ProportionTool.apply(wearer, ProportionTool.capture(wearer), fit)
	var fitted: PartKit = kit.duplicate()
	fitted.parts = wearer.parts
	fitted.bones = wearer.rig.bones.filter(
		func(bone: BoneDefinition) -> bool: return bone.group == kit.group
	)
	return fitted
