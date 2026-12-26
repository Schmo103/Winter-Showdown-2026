class_name DragonTurn
extends RefCounted
## Turns a dragon around like a body with depth, though it is drawn flat.
##
## Every piece of it goes around by itself: the head first, then the neck and the body. The tail disappears
## behind the body and comes out on the other side, piece after piece. A piece that points at the viewer gets
## shorter but not thinner. In the middle the dragon is seen from the front, with one wing on each side. The
## drawing is mirrored once the body is halfway, see [method is_past_middle].

## When each piece starts to turn, as a share of the whole turn, and how long it takes.
const STARTS: Dictionary[StringName, float] = {
	&"head": 0.0, &"jaw": 0.0, &"neck_3": 0.05, &"neck_2": 0.1, &"neck_1": 0.14, &"body": 0.17, &"hips": 0.17,
}
const TAKES: float = 0.54
## How much later each piece of the tail comes out than the one before it, and how long each takes.
const TAIL_LATE: float = 0.06
const TAIL_TAKES: float = 0.28
## The shortest a piece gets, as a share of its length. It is as thick as before then.
const SHORTEST: float = 0.38
const SHORTEST_TAIL: float = 0.1
## The thinnest a wing gets as it swings over to the other side.
const THINNEST: float = 0.1
## How far the legs are apart, seen from the front, in character pixels.
const LEGS_APART: float = 6.5
const WINGS_APART: float = 5.0


## Returns how far [param bone] has turned, from 0 to PI.
static func angle_of(bone: StringName, turn: float) -> float:
	var share: float = clampf((turn - STARTS.get(bone, STARTS[&"body"])) / TAKES, 0.0, 1.0)
	return PI * share * share * (3.0 - 2.0 * share)


## Returns whether the body faces the new side already.
static func is_past_middle(turn: float) -> bool:
	return turn >= STARTS[&"body"] + TAKES * 0.5


## Moves [param nodes] from how they are posed to how that is seen at [param turn] of the way around.
static func show(bones: Array[BoneDefinition], nodes: Dictionary[StringName, Node2D], turn: float) -> void:
	var side: float = -1.0 if is_past_middle(turn) else 1.0
	var posed: Dictionary[StringName, Transform2D] = {}
	var seen: Dictionary[StringName, Transform2D] = {}
	for bone: BoneDefinition in bones:
		var id: StringName = bone.name
		var own: Transform2D = nodes[id].transform
		var parent: Transform2D = posed.get(bone.parent_name, Transform2D.IDENTITY)
		var seen_parent: Transform2D = seen.get(bone.parent_name, Transform2D.IDENTITY)
		posed[id] = parent * own
		if id.begins_with("wing"):
			seen[id] = seen_parent * own
			if id.ends_with("_1"):
				_swing_wing(seen, posed, id, turn)
		elif id.begins_with("tail"):
			seen[id] = _shorten(posed[id], bone.tip, _show_tail(id, turn), SHORTEST_TAIL, true)
			seen[id].origin = seen_parent * own.origin
		else:
			var root: StringName = _root_of(id)
			var angle: float = angle_of(root, turn)
			seen[id] = _shorten(posed[id], bone.tip, cos(angle) * side, SHORTEST, not id.begins_with("neck"))
			seen[id].origin = seen_parent * own.origin
			if id.begins_with("thigh") or id.begins_with("arm"):
				seen[id].origin.x += sin(angle) * LEGS_APART * (1.0 if id.ends_with("far") else -1.0)
		nodes[id].transform = seen_parent.affine_inverse() * seen[id]


## Returns the piece of the body that [param bone] turns with.
static func _root_of(bone: StringName) -> StringName:
	if STARTS.has(bone):
		return bone
	for leg: String in ["thigh", "shin", "foot"]:
		if bone.begins_with(leg):
			return &"hips"
	return &"body"


## Returns how much of the width of [param piece] of the tail is left.
static func _show_tail(piece: StringName, turn: float) -> float:
	if not is_past_middle(turn):
		return cos(angle_of(&"body", turn))
	var late: float = (piece.right(1).to_int() - 1) * TAIL_LATE
	var share: float = (turn - STARTS[&"body"] - TAKES * 0.5 - late) / TAIL_TAKES
	return sin(clampf(share, 0.0, 1.0) * PI * 0.5)


## The far wing swings over to the other side in the first half. In the second half that wing is the near one,
## and the other wing swings over behind the body.
static func _swing_wing(
	seen: Dictionary[StringName, Transform2D],
	posed: Dictionary[StringName, Transform2D],
	id: StringName,
	turn: float
) -> void:
	var angle: float = angle_of(&"body", turn)
	var is_far: bool = id.contains("far")
	var wide: float = cos(angle * 2.0) if is_far else 1.0
	if absf(wide) < THINNEST:
		wide = THINNEST if wide >= 0.0 else -THINNEST
	var place: Vector2 = seen[id].origin
	place.x += sin(angle) * WINGS_APART * (1.0 if is_far else -1.0)
	seen[id] = Transform2D(0.0, Vector2(wide, 1.0), 0.0, Vector2.ZERO) * posed[id]
	seen[id].origin = place


## Returns [param bone] made shorter along the way to its [param tip], but no shorter than [param least]. How
## much of the width of the picture is left is [param wide], below 0 when it points the other way. It is mirrored
## then if it [param has_top]. The neck stands up, so it has none, and would tear where half of it is mirrored.
static func _shorten(bone: Transform2D, tip: Vector2, wide: float, least: float, has_top: bool) -> Transform2D:
	var way: Vector2 = bone.basis_xform(tip).normalized()
	var side: float = 1.0 if wide >= 0.0 else -1.0
	var short: Vector2 = Vector2(way.x * side * maxf(absf(wide), least), way.y)
	var turned: Vector2 = short.normalized()
	var from: Transform2D = Transform2D(way, way.orthogonal(), Vector2.ZERO)
	var to: Transform2D = Transform2D(short, turned.orthogonal() * (side if has_top else 1.0), Vector2.ZERO)
	return to * from.affine_inverse() * Transform2D(bone.x, bone.y, Vector2.ZERO)
