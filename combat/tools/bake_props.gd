extends "res://map/tools/bake.gd"
## Turns the drawings in [code]combat/finishers/pieces[/code] into the pictures that finishers
## show, as [code]map/tools/bake.gd[/code] does for the map.
##
## Run it after editing a piece, with a window (it draws nothing with --headless):
## [codeblock]godot -s res://combat/tools/bake_props.gd -- bell wolf[/codeblock]
## Without names it bakes every thing.

const LOOSE: String = "user://baked_%s.png"


func _initialize() -> void:
	pieces = "res://combat/finishers/pieces/%s.tres"
	textures = LOOSE
	pixels = FinisherArt.DETAIL
	haze = {}
	var chosen: PackedStringArray = OS.get_cmdline_user_args()
	for thing: String in FinisherArt.THINGS:
		if chosen.is_empty() or chosen.has(thing):
			await _bake_strip(thing)
	quit()


## Bakes all drawings of a thing and puts them next to each other in one picture.
func _bake_strip(thing: String) -> void:
	var count: int = FinisherArt.DRAWINGS.get(thing, 1)
	var strip: Image = null
	for drawing: int in count:
		var piece: String = thing if count == 1 else "%s_%d" % [thing, drawing + 1]
		areas = {piece: FinisherArt.THINGS[thing]}
		await _bake(piece)
		var picture: Image = Image.load_from_file(LOOSE % piece)
		var size: Vector2i = picture.get_size()
		if strip == null:
			strip = Image.create_empty(size.x * count, size.y, false, picture.get_format())
		strip.blit_rect(picture, Rect2i(Vector2i.ZERO, size), Vector2i(size.x * drawing, 0))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LOOSE % piece))
	strip.save_png(FinisherArt.PICTURES % thing)
