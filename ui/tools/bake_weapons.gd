extends SceneTree
## Makes the large pictures of the game's weapons that [code]paint_menu_scene.py[/code] puts in the
## snow of the main menu. It draws the weapon kits of the Character Designer with its own ink.
##
## Run it with a window (it draws nothing with --headless):
## [codeblock]godot -s res://ui/tools/bake_weapons.gd[/codeblock]

const PartSurface: GDScript = preload(
	"res://addons/character_designer/editor/tools/part_surface.gd"
)
const KITS: String = "res://addons/character_designer/presets/kits/%s.tres"
const PICTURES: String = "res://ui/tools/weapons/%s.png"
const WEARER: CharacterDefinition = preload("res://characters/sellsword.tres")
const WEAPONS: Dictionary[String, String] = {
	"greatsword": "weapon/hero_greatsword",
	"spear": "weapon/hero_spear",
	"bearded_axe": "weapon/hero_bearded_axe",
	"sword": "weapon/hero_sword",
	"flail": "weapon/hero_flail",
	"round_shield": "shield/hero_round_shield",
}
## How many pixels the longer side has.
const SIZE: float = 1000.0


func _initialize() -> void:
	# The first drawing after the start comes out empty while the ink gets ready.
	for frame: int in 10:
		await process_frame
	for weapon: String in WEAPONS:
		await _bake(weapon, load(KITS % WEAPONS[weapon]))
	quit()


func _bake(weapon: String, kit: PartKit) -> void:
	var shown: CharacterDefinition = CharacterDefinition.new()
	shown.rig = WEARER.rig.duplicate_deep(Resource.DEEP_DUPLICATE_ALL)
	shown.rig.bones = kit.swap_bones(shown.rig)
	shown.motion_set = WEARER.motion_set
	shown.style = WEARER.style
	shown.parts = kit.swap_into([], WEARER.rig)
	shown.palette = Palette.new()
	shown.palette.colors = kit.add_missing_colors(WEARER.palette.colors)
	var viewport: SubViewport = SubViewport.new()
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var character: ProceduralCharacter2D = ProceduralCharacter2D.new()
	character.auto_animate = false
	character.definition = shown
	viewport.add_child(character)
	character.show_rest_pose()

	var points: PackedVector2Array = []
	for part: BodyPart in shown.parts:
		points.append_array(
			PartSurface.transform_of(character, part) * PartSurface.outline_of(part)
		)
	var area: Rect2 = PartSurface.bounds_of(points).grow(3.0)
	var zoom: float = SIZE / maxf(area.size.x, area.size.y)
	viewport.size = Vector2i(area.size * zoom)
	character.scale = Vector2.ONE * zoom
	character.position = -area.position * zoom
	await process_frame
	# The addon sizes this for a character. It has to cover the whole weapon.
	var reset: Node2D = character.find_child("BlendingReset", true, false)
	reset.position = area.position
	reset.scale = area.size
	for frame: int in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	var picture: Image = viewport.get_texture().get_image()
	# A see-through viewport holds colors that are already multiplied by their opacity.
	for y: int in picture.get_height():
		for x: int in picture.get_width():
			var color: Color = picture.get_pixel(x, y)
			if color.a > 0.0 and color.a < 1.0:
				var solid: Color = (color / color.a).clamp()
				picture.set_pixel(x, y, Color(solid, color.a))
	picture = picture.get_region(picture.get_used_rect())
	print("%s: %s" % [weapon, error_string(picture.save_png(PICTURES % weapon))])
	viewport.queue_free()
