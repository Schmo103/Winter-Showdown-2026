class_name FinisherGhosts
extends Node2D
## Pictures of a fighter that stay behind when they are gone already: after-images, shadows and blades that
## strike once more.
##
## Each is taken by a small view of its own that sees only that fighter, for one frame. So it costs as much as
## one more fighter in that frame, and nearly nothing after it.

class Ghost:
	extends RefCounted
	var sprite: Sprite2D
	var paint: ShaderMaterial
	var view: SubViewport
	var speed: Vector2
	var life: float
	var age: float = 0.0


const SHADER: Shader = preload("res://combat/finishers/ghost.gdshader")
## What a picture covers around the feet, in pixels for a fighter of the usual size, and its picture pixels per
## pixel.
const AREA: Rect2 = Rect2(-125.0, -140.0, 250.0, 190.0)
const DETAIL: float = 3.0
const MOST: int = 9
## The layers of [member CanvasItem.visibility_layer] that single out a fighter. Several can be needed at once.
const FIRST_LAYER: int = 10
const LAYERS: int = 8

static var _next_layer: int = 0

var _ghosts: Array[Ghost] = []
var _views: Array[SubViewport] = []
## The layer of each fighter who is singled out.
var _layers: Dictionary[DamageableCharacter, int] = {}


func _init() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## Leaves a picture of [param character] as they are now, in [param color]. See [code]ghost.gdshader[/code] for
## [param mode] and [param real]. [param order] is its z index.
func leave(
	character: DamageableCharacter,
	size: float,
	color: Color,
	strength: float,
	real: float,
	mode: int,
	life: float,
	shift: Vector2,
	speed: Vector2,
	order: int
) -> void:
	if DisplayServer.get_name() == "headless" or _ghosts.size() >= MOST:
		return
	var view: SubViewport = _views.pop_back() if not _views.is_empty() else _create_view()
	var place: Vector2 = character.global_position
	view.canvas_cull_mask = 1 << _single_out(character)
	var scale_now: float = DETAIL / size
	view.canvas_transform = Transform2D(
		0.0, Vector2.ONE * scale_now, 0.0, -AREA.position * DETAIL - place * scale_now
	)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var ghost: Ghost = Ghost.new()
	ghost.view = view
	ghost.speed = speed
	ghost.life = life
	ghost.paint = ShaderMaterial.new()
	ghost.paint.shader = SHADER
	ghost.paint.set_shader_parameter(&"tint", Vector3(color.r, color.g, color.b))
	ghost.paint.set_shader_parameter(&"strength", strength)
	ghost.paint.set_shader_parameter(&"real", real)
	ghost.paint.set_shader_parameter(&"mode", mode)
	ghost.sprite = Sprite2D.new()
	ghost.sprite.texture = view.get_texture()
	ghost.sprite.material = ghost.paint
	ghost.sprite.centered = false
	ghost.sprite.scale = Vector2.ONE / scale_now
	ghost.sprite.position = place + AREA.position * size + shift
	ghost.sprite.z_index = order
	add_child(ghost.sprite)
	_ghosts.append(ghost)


func step(delta: float) -> void:
	for ghost: Ghost in _ghosts:
		ghost.age += delta
		ghost.sprite.position += ghost.speed * delta
		ghost.paint.set_shader_parameter(&"gone", clampf(ghost.age / ghost.life, 0.0, 1.0))
		if ghost.age >= ghost.life:
			ghost.sprite.queue_free()
			_views.append(ghost.view)
	_ghosts = _ghosts.filter(func(ghost: Ghost) -> bool: return ghost.age < ghost.life)


func is_empty() -> bool:
	return _ghosts.is_empty()


func _exit_tree() -> void:
	for character: DamageableCharacter in _layers:
		if is_instance_valid(character):
			_mark(character, 1 << _layers[character], false)


func _create_view() -> SubViewport:
	var view: SubViewport = SubViewport.new()
	view.size = Vector2i(AREA.size * DETAIL)
	view.transparent_bg = true
	view.disable_3d = true
	view.world_2d = get_world_2d()
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	return view


## Puts everything of [param character] on a layer of its own too, and returns it.
func _single_out(character: DamageableCharacter) -> int:
	if _layers.has(character):
		return _layers[character]
	var layer: int = FIRST_LAYER + _next_layer
	_next_layer = (_next_layer + 1) % LAYERS
	_layers[character] = layer
	_mark(character, 1 << layer, true)
	# What they are in has to be seen too. It draws nothing itself.
	var above: Node = character.get_parent()
	while above != null:
		if above is CanvasItem:
			(above as CanvasItem).visibility_layer |= 1 << layer
		above = above.get_parent()
	return layer


func _mark(node: Node, bit: int, on: bool) -> void:
	var item: CanvasItem = node as CanvasItem
	if item != null:
		item.visibility_layer = item.visibility_layer | bit if on else item.visibility_layer & ~bit
	for child: Node in node.get_children(true):
		_mark(child, bit, on)
