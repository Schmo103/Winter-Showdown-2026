class_name ClimbFinder
extends RefCounted
## Looks for ladders, walls and ledges around a body.
##
## A ladder is an [Area2D] in the group "ladder" with a rectangle as its shape: as high as the
## ladder, from the floor it stands on to the floor it leads to. Walls and ledges are the solid
## bodies of the level, and those on layers that fighters walk past but can climb.

const LADDER_GROUP: StringName = &"ladder"
## How level a floor has to be to pull up onto, and how upright a wall, as the part of their
## normal that counts.
const STRAIGHT: float = 0.95
## How far apart a wall is felt for its top.
const WALL_STEP: float = 8.0
const TALLEST_WALL: float = 1600.0
## Height above the feet of the lowest place where a wall is felt.
const FOOT_ROOM: float = 6.0
## How far an edge can be behind the middle of the body and still be found.
const PAST_FACE: float = 16.0
## Height of the head above the feet.
const HEAD_HEIGHT: float = 95.0
const MOST_BODIES: int = 8

var body: CharacterBody2D
## Physics layers of what can be climbed.
var mask: int = 1
## Physics layers of what is in the way of the body.
var solid_mask: int = 1


func _init(for_body: CharacterBody2D, climb_layers: int) -> void:
	body = for_body
	solid_mask = for_body.collision_mask
	mask = solid_mask | climb_layers


## Returns the place of the nearest ladder with its middle within [param reach] of the body and
## its height beside the feet, or an empty rectangle.
func find_ladder(reach: float, slack: float) -> Rect2:
	var feet: Vector2 = body.global_position
	var found: Rect2 = Rect2()
	var nearest: float = reach
	for node: Node in body.get_tree().get_nodes_in_group(LADDER_GROUP):
		var place: Rect2 = _place_of(node as Area2D)
		var away: float = absf(place.get_center().x - feet.x)
		var is_beside: bool = feet.y > place.position.y - slack and feet.y < place.end.y + slack
		if place.has_area() and is_beside and away <= nearest:
			nearest = away
			found = place
	return found


## Returns the x of an upright solid face within [param reach] on the [param side], between the
## feet and [param height] above them, or NAN. The face can also be up to [param past] behind the
## middle of the body.
func find_wall(side: float, reach: float, height: float, past: float = PAST_FACE) -> float:
	var face: float = NAN
	for share: float in [0.0, 0.5, 1.0]:
		var hit: Dictionary = _feel(side, lerpf(FOOT_ROOM, height, share), reach, false, past)
		if hit.is_empty() or _is_covered(hit["position"] as Vector2, side):
			return NAN
		face = (hit["position"] as Vector2).x
	return face


## Returns how high above the feet the face at [param face] ends, or 0 if it does not.
func find_wall_top(face: float, side: float) -> float:
	var reach: float = (face - body.global_position.x) * side + 2.0
	var past: float = 4.0 - reach
	var height: float = FOOT_ROOM
	while height < TALLEST_WALL:
		if _feel(side, height + WALL_STEP, reach, false, past).is_empty():
			var top: Dictionary = _floor_at(face + side * 2.0, height + WALL_STEP + 1.0, 0.0)
			return body.global_position.y - (top["position"] as Vector2).y if top else 0.0
		height += WALL_STEP
	return 0.0


## Returns the edge of a floor to climb onto within [param reach] on the [param side], from
## [param lowest] to [param highest] above the feet. Returns [constant Vector2.INF] if there is
## none.
func find_ledge(side: float, reach: float, lowest: float, highest: float) -> Vector2:
	var feet: Vector2 = body.global_position
	var top: Dictionary = _floor_at(feet.x + side * reach, highest, lowest)
	if top.is_empty():
		return Vector2.INF
	var height: float = feet.y - (top["position"] as Vector2).y
	var face: Dictionary = _feel(side, height - 3.0, reach, true)
	if face.is_empty():
		return Vector2.INF
	return Vector2((face["position"] as Vector2).x, (top["position"] as Vector2).y)


## Returns whether there is a floor right under [param place].
func has_floor(place: Vector2, slack: float = 6.0) -> bool:
	return not _cast(place - Vector2(0.0, slack), place + Vector2(0.0, slack), true).is_empty()


## Returns how far the next floor is below the body, up to [param most].
func floor_below(most: float) -> float:
	var feet: Vector2 = body.global_position
	var hit: Dictionary = _cast(feet - Vector2(0.0, 2.0), feet + Vector2(0.0, most), true)
	return (hit["position"] as Vector2).y - feet.y if hit else most


## Returns how much room there is over the head, up to [param most].
func room_above(most: float) -> float:
	var from: Vector2 = body.global_position - Vector2(0.0, HEAD_HEIGHT)
	var hit: Dictionary = _cast(from, from - Vector2(0.0, most), false, solid_mask)
	return from.y - (hit["position"] as Vector2).y if hit else most


## Returns how far the face at [param face] goes on below the feet, up to [param most].
func wall_below(face: float, side: float, most: float) -> float:
	var reach: float = (face - body.global_position.x) * side + 2.0
	var past: float = 4.0 - reach
	var depth: float = 0.0
	while depth < most and not _feel(side, -depth - 1.0, reach, false, past).is_empty():
		depth += WALL_STEP
	return minf(depth, most)


## Returns whether the body fits at [param place], standing.
func has_room(place: Vector2) -> bool:
	var space: PhysicsDirectSpaceState2D = body.get_world_2d().direct_space_state
	for owner: int in body.get_shape_owners():
		var query: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
		query.shape = body.shape_owner_get_shape(owner, 0)
		var local: Transform2D = body.shape_owner_get_transform(owner)
		query.transform = Transform2D(0.0, place - Vector2(0.0, 2.0)) * local
		query.collision_mask = solid_mask
		query.exclude = [body.get_rid()]
		for hit: Dictionary in space.intersect_shape(query, MOST_BODIES):
			if not hit["collider"] is CharacterBody2D and not is_one_way(hit):
				return false
	return true


## Returns whether [param hit], from a query of the physics space, is a one-way platform.
static func is_one_way(hit: Dictionary) -> bool:
	var solid: CollisionObject2D = hit["collider"] as CollisionObject2D
	if solid == null:
		return false
	return solid.is_shape_owner_one_way_collision_enabled(
		solid.shape_find_owner(hit["shape"] as int)
	)


func _place_of(area: Area2D) -> Rect2:
	if area == null:
		return Rect2()
	for child: Node in area.get_children():
		var collider: CollisionShape2D = child as CollisionShape2D
		if collider != null and collider.shape is RectangleShape2D:
			return collider.global_transform * collider.shape.get_rect()
	return Rect2()


## Feels for an upright face [param height] above the feet.
func _feel(
	side: float, height: float, reach: float, with_one_way: bool, past: float = PAST_FACE
) -> Dictionary:
	var from: Vector2 = body.global_position - Vector2(0.0, height)
	var back: Vector2 = Vector2(side * past, 0.0)
	var hit: Dictionary = _cast(from - back, from + Vector2(side * reach, 0.0), with_one_way)
	if hit and (hit["normal"] as Vector2).x * -side < STRAIGHT:
		return {}
	return hit


## Returns whether the face at [param place] is inside another piece of the level.
func _is_covered(place: Vector2, side: float) -> bool:
	var query: PhysicsPointQueryParameters2D = PhysicsPointQueryParameters2D.new()
	query.position = place - Vector2(side, 0.0)
	query.collision_mask = mask
	for hit: Dictionary in body.get_world_2d().direct_space_state.intersect_point(query):
		if not hit["collider"] is CharacterBody2D and not is_one_way(hit):
			return true
	return false


## Feels downward for a level floor, between two heights above the feet.
func _floor_at(x: float, from_height: float, to_height: float) -> Dictionary:
	var feet: float = body.global_position.y
	var hit: Dictionary = _cast(Vector2(x, feet - from_height), Vector2(x, feet - to_height), true)
	if hit and (hit["normal"] as Vector2).y > -STRAIGHT:
		return {}
	return hit


## Returns the first piece of the level on the way. Other fighters do not count.
func _cast(from: Vector2, to: Vector2, with_one_way: bool, layers: int = mask) -> Dictionary:
	var ignored: Array[RID] = [body.get_rid()]
	for attempt: int in MOST_BODIES:
		var query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
			from, to, layers, ignored
		)
		var hit: Dictionary = body.get_world_2d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			return hit
		if not hit["collider"] is CharacterBody2D and (with_one_way or not is_one_way(hit)):
			return hit
		ignored.append(hit["rid"] as RID)
	return {}
