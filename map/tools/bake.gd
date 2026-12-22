extends SceneTree
## Turns the drawings in [code]map/bell_gate/pieces[/code] into the pictures the map shows.
## A finished picture costs next to nothing to draw, while the ink shader costs a lot on
## something as big as a map.
##
## Run it after editing a piece, with a window (it draws nothing with --headless):
## [codeblock]godot -s res://map/tools/bake.gd -- arch bell[/codeblock]
## Without names it bakes every piece.

const PIECES: String = "res://map/bell_gate/pieces/%s.tres"
const TEXTURES: String = "res://map/bell_gate/textures/%s.png"
const SHRINK: Shader = preload("res://map/tools/bake_shrink.gdshader")
## Pieces are drawn at this many times the picture's size and then shrunk, for clean edges.
const OVERSAMPLING: int = 2
const AIR: Color = Color(0.60, 0.65, 0.67)

## What part of each piece is in the picture, in its own pixels. The scene counts on it.
const AREAS: Dictionary[String, Rect2] = {
	"terrace": Rect2(-464, -10, 928, 112),
	"crag": Rect2(-470, 0, 940, 540),
	"pier": Rect2(-42, -204, 84, 212),
	"arch": Rect2(-156, -310, 312, 170),
	"bell": Rect2(-84, -242, 168, 92),
	"ledge_left": Rect2(-352, -266, 244, 240),
	"ledge_right": Rect2(108, -162, 244, 178),
	"banner": Rect2(-38, -12, 76, 134),
	"brazier": Rect2(-36, -76, 72, 84),
	"flame_1": Rect2(-32, -76, 64, 88),
	"flame_2": Rect2(-32, -76, 64, 88),
	"flame_3": Rect2(-32, -76, 64, 88),
	"statue": Rect2(-48, -112, 96, 120),
	"plinth": Rect2(-56, -46, 112, 56),
	"graves": Rect2(-84, -76, 168, 88),
	"dead_tree": Rect2(-130, -190, 260, 206),
	"fallen_blade": Rect2(-34, -104, 68, 116),
	"pines/pine_1": Rect2(-84, -306, 168, 314),
	"pines/pine_2": Rect2(-88, -276, 176, 284),
	"pines/pine_3": Rect2(-78, -336, 156, 344),
	"pines/pine_4": Rect2(-82, -226, 164, 234),
}
## Picture pixels per piece pixel.
const SCALE: float = 2.0
## How much air is in front of far things, at the top and at the bottom of the picture.
const HAZE: Dictionary[String, Vector2] = {
	"dead_tree": Vector2(0.16, 0.16),
	"statue": Vector2(0.12, 0.12),
	"plinth": Vector2(0.12, 0.12),
	"graves": Vector2(0.14, 0.14),
	"pier": Vector2(0.1, 0.1),
	"ledge_left": Vector2(0.05, 0.05),
	"ledge_right": Vector2(0.05, 0.05),
	"arch": Vector2(0.05, 0.05),
	"bell": Vector2(0.12, 0.12),
	"crag": Vector2(0.0, 0.30),
}


func _initialize() -> void:
	var chosen: PackedStringArray = OS.get_cmdline_user_args()
	for piece: String in AREAS:
		if chosen.is_empty() or chosen.has(piece):
			await _bake(piece)
	quit()


func _bake(piece: String) -> void:
	var area: Rect2 = AREAS[piece]
	var size: Vector2i = Vector2i(area.size * SCALE)
	var zoom: float = float(size.x * OVERSAMPLING) / area.size.x

	var drawing: SubViewport = _add_viewport(size * OVERSAMPLING)
	var character: ProceduralCharacter2D = ProceduralCharacter2D.new()
	character.definition = load(PIECES % piece.get_file())
	character.scale = Vector2.ONE * zoom
	character.position = -area.position * zoom
	drawing.add_child(character)
	await process_frame
	# The addon sizes this for a character. It has to cover the whole piece, or a dark box
	# is left around it.
	var reset: Node2D = character.find_child("BlendingReset", true, false)
	reset.position = area.position
	reset.scale = area.size

	var shrunk: SubViewport = _add_viewport(size)
	var picture: Sprite2D = Sprite2D.new()
	picture.texture = drawing.get_texture()
	picture.centered = false
	picture.scale = Vector2.ONE / OVERSAMPLING
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = SHRINK
	var haze: Vector2 = HAZE.get(piece, Vector2.ZERO)
	material.set_shader_parameter(&"air", AIR)
	material.set_shader_parameter(&"air_at_top", haze.x)
	material.set_shader_parameter(&"air_at_bottom", haze.y)
	picture.material = material
	shrunk.add_child(picture)
	for frame: int in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var error: Error = shrunk.get_texture().get_image().save_png(TEXTURES % piece)
	print("%s: %s" % [piece, error_string(error)])
	drawing.queue_free()
	shrunk.queue_free()


func _add_viewport(size: Vector2i) -> SubViewport:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = size
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	return viewport
