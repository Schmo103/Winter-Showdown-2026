class_name LoosePiece
extends RigidBody2D
## Something that came off a fighter: a limb, a piece of armor or a weapon. It flies, bounces
## and stays where it lands. Only for show.

const GROUP: StringName = &"loose_pieces"
## The oldest pieces disappear when there are more than this many.
const MOST: int = 12
const GROUND_MASK: int = 1
const THINNEST: float = 2.0
const METALS: Array[StringName] = [&"steel", &"brass", &"iron"]
const HELD: Array[StringName] = [&"weapon", &"shield", &"held_item"]


## Draws parts like a fighter does, with what is painted already.
class Drawing:
	extends ProceduralCharacter2D

	func _create_renderer(part: BodyPart, palette: Palette, style: ArtStyle) -> Node2D:
		if not part is ShapePart:
			return super(part, palette, style)
		var renderer: SwiftShapeRenderer = SwiftShapeRenderer.new()
		renderer.setup(part as ShapePart, palette, style)
		return renderer


## Draws the piece, in the style of the character it came from.
var _drawing: ProceduralCharacter2D


## Makes [param parts] of [param character] fly off, just as they are posed now.
static func create(
	character: DamageableCharacter, parts: Array[BodyPart], velocity: Vector2, spin: float
) -> LoosePiece:
	if parts.is_empty():
		return null
	var piece: LoosePiece = LoosePiece.new()
	piece.add_to_group(GROUP)
	piece.collision_layer = 0
	piece.collision_mask = GROUND_MASK
	piece.linear_velocity = velocity
	piece.angular_velocity = spin
	piece.angular_damp = 1.2
	var skin: PhysicsMaterial = PhysicsMaterial.new()
	skin.bounce = 0.25
	skin.friction = 0.8
	piece.physics_material_override = skin
	piece._fit_around(character, parts)
	piece._draw_like(character, parts)
	var world: Node = character.get_parent().get_parent()
	world.add_child(piece)
	piece._take_pose(character)
	Ragdoll.pass_through(piece, character.global_position, absf(character.global_scale.x))
	var others: Array[Node] = world.get_tree().get_nodes_in_group(GROUP)
	for index: int in others.size() - MOST:
		others[index].queue_free()
	return piece


## Returns whether it is a part of a body, and not only armor or something they held.
func is_limb() -> bool:
	return _drawing.definition.parts.any(func(part: BodyPart) -> bool:
		return not is_held(part) and part is FilledPart and not (part as FilledPart).color_slot in METALS)


func is_metal() -> bool:
	return _drawing.definition.parts.any(func(part: BodyPart) -> bool:
		return part is FilledPart and (part as FilledPart).color_slot in METALS)


static func is_held(part: BodyPart) -> bool:
	return part.group in HELD


## Puts a capsule around the parts, as long and as thick as they are.
func _fit_around(character: DamageableCharacter, parts: Array[BodyPart]) -> void:
	var points: PackedVector2Array = []
	for part: BodyPart in parts:
		if part is ShapePart:
			var place: Transform2D = character.get_bone(part.bone_name).global_transform
			place *= Transform2D(part.rotation, part.offset)
			points.append_array(place * (part as ShapePart).points)
	if points.is_empty():
		points.append(character.get_bone(parts[0].bone_name).global_position)
	var middle: Vector2 = Vector2.ZERO
	for point: Vector2 in points:
		middle += point / points.size()
	var far: Vector2 = Vector2.RIGHT
	for point: Vector2 in points:
		if point.distance_squared_to(middle) > far.length_squared():
			far = point - middle
	var along: Vector2 = far.normalized()
	var low: Vector2 = Vector2(INF, INF)
	var high: Vector2 = Vector2(-INF, -INF)
	for point: Vector2 in points:
		var spot: Vector2 = Vector2(
			(point - middle).dot(along), (point - middle).dot(along.orthogonal())
		)
		low = low.min(spot)
		high = high.max(spot)
	var center: Vector2 = (low + high) * 0.5
	position = middle + along * center.x + along.orthogonal() * center.y
	var shape: CapsuleShape2D = CapsuleShape2D.new()
	shape.radius = maxf((high.y - low.y) * 0.36, THINNEST)
	shape.height = maxf((high.x - low.x) * 0.95, shape.radius * 2.0)
	var collision: CollisionShape2D = CollisionShape2D.new()
	collision.shape = shape
	collision.rotation = along.angle() + PI / 2.0
	add_child(collision)


func _draw_like(character: DamageableCharacter, parts: Array[BodyPart]) -> void:
	var definition: CharacterDefinition = CharacterDefinition.new()
	definition.rig = character.definition.rig
	definition.palette = character.definition.palette
	definition.style = character.definition.style
	definition.parts = parts
	_drawing = Drawing.new()
	_drawing.auto_animate = false
	_drawing.style_override = character.style_override
	_drawing.definition = definition
	_drawing.position = character.global_position - position
	_drawing.scale = character.global_scale
	add_child(_drawing)


## Copies the pose the character is in. The bones never move again.
func _take_pose(character: DamageableCharacter) -> void:
	_drawing.get_rig_root().scale = character.get_rig_root().scale
	for bone: StringName in _drawing.get_bone_names():
		_drawing.get_bone(bone).transform = character.get_bone(bone).transform
	_drawing._layers.follow_bones(_drawing._bones.values())
	for part: PosedPartRenderer in _drawing._posed_parts:
		part.show_rest(_drawing._bones)
	BlendingCover.cover_all(_drawing._layers)
