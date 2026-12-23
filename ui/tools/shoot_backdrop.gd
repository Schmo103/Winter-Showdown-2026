extends SceneTree
## Takes the picture of the mountains that stands behind the menus, so that those do not have to
## draw a whole map. Needs a window:
## [codeblock]godot -s res://ui/tools/shoot_backdrop.gd[/codeblock]

const MAP: PackedScene = preload("res://map/bell_gate/bell_gate.tscn")
const TARGET: String = "res://ui/pictures/backdrop.jpg"
const SIZE: Vector2i = Vector2i(1920, 1080)
const TINT: Color = Color(0.5, 0.52, 0.6)


func _initialize() -> void:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var map: Node2D = MAP.instantiate()
	for part: Node in map.get_children():
		if part is CanvasItem and part.name != &"Backdrop":
			(part as CanvasItem).hide()
	viewport.add_child(map)
	var camera: Camera2D = Camera2D.new()
	camera.position = Vector2(0.0, -230.0)
	camera.zoom = Vector2.ONE * SIZE.x / 1280.0
	viewport.add_child(camera)
	for frame: int in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	var picture: Image = viewport.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	for y: int in SIZE.y:
		# Darker toward the bottom, where there is most to read.
		var tint: Color = TINT.lerp(TINT * 0.45, smoothstep(0.35, 1.0, float(y) / SIZE.y))
		for x: int in SIZE.x:
			picture.set_pixel(x, y, picture.get_pixel(x, y) * tint)
	print(error_string(picture.save_jpg(TARGET, 0.88)))
	quit()
