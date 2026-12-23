class_name LevelMap
extends RefCounted
## The floors of a level and the ways between them: jumps, drops, ladders and walls. A fighter
## that nobody plays finds its way with it.
##
## It is read from the level itself, so a new map needs nothing extra. Floors are the tops of
## level rectangles that fighters stand on. Ladders and walls are what [ClimbFinder] knows.

enum Way { JUMP, LEAP, GRAB, LADDER, WALL, DROP, FALL }

## Room a fighter keeps to the end of a floor, in pixels.
const EDGE_ROOM: float = 14.0
## How far from a wall or the edge of a platform it stands to grab it.
const GRAB_ROOM: float = 20.0
## Part of the height and of the width of a jump that it counts on.
const SURE_HEIGHT: float = 0.94
const SURE_WIDTH: float = 0.8
## How much higher than it jumps an edge can be to be grabbed in the air, in pixels.
const GRAB_HEIGHT: float = 75.0
const CLIMB_SPEED: float = 160.0
## The lowest wall that [ClimbControls] climbs, in pixels.
const LOWEST_WALL: float = 75.0
## Steps in which the space below a floor is looked at.
const STEP: float = 12.0
const DEEPEST: float = 2000.0


## A level piece of ground.
class Floor:
	extends RefCounted
	var left: float
	var right: float
	var height: float
	var is_one_way: bool
	var links: Array[Link] = []

	func holds(place: Vector2, slack: float) -> bool:
		return place.x >= left - EDGE_ROOM and place.x <= right + EDGE_ROOM \
			and absf(place.y - height) <= slack

	func nearest_x(x: float) -> float:
		return clampf(x, minf(left + EDGE_ROOM, mid()), maxf(right - EDGE_ROOM, mid()))

	func mid() -> float:
		return (left + right) * 0.5


## One way from a floor to another.
class Link:
	extends RefCounted
	var way: Way
	var from: Floor
	var to: Floor
	## Where on [member from] it starts, from x to y.
	var start: Vector2
	## Which way to steer, or 0.
	var side: float = 0.0
	## Where on [member to] it ends, or NAN for right where it starts.
	var end: float = NAN
	## About how long it takes, in seconds.
	var time: float = 0.5


var floors: Array[Floor] = []

var _movement: PlatformerMovement


## Reads the level that [param body] is in, for someone who moves as [param movement] says.
func _init(body: CharacterBody2D, movement: PlatformerMovement, climb_layers: int) -> void:
	_movement = movement
	var walls: Array[Rect2] = []
	for node: Node in body.get_tree().root.find_children("*", "StaticBody2D", true, false):
		var solid: StaticBody2D = node as StaticBody2D
		for child: Node in solid.get_children():
			var shape: CollisionShape2D = child as CollisionShape2D
			if shape == null or shape.disabled or not shape.shape is RectangleShape2D:
				continue
			var box: Rect2 = shape.global_transform * shape.shape.get_rect()
			if solid.collision_layer & body.collision_mask:
				_add_floor(box, shape.one_way_collision)
			if solid.collision_layer & (climb_layers | body.collision_mask):
				if not shape.one_way_collision:
					walls.append(box)
	for from: Floor in floors:
		_link_down(from)
		for to: Floor in floors:
			if to != from:
				_link_jump(from, to)
	for wall: Rect2 in walls:
		_link_wall(wall)
	for node: Node in body.get_tree().get_nodes_in_group(ClimbFinder.LADDER_GROUP):
		_link_ladder(node)


## Returns the floor that a body at [param place] stands on, or null.
func floor_at(place: Vector2, slack: float = 8.0) -> Floor:
	for floor: Floor in floors:
		if floor.holds(place, slack):
			return floor
	return null


## Returns the first floor below [param place], or null.
func floor_below(place: Vector2, except: Floor = null) -> Floor:
	var found: Floor = null
	for floor: Floor in floors:
		if floor == except or place.x < floor.left or place.x > floor.right:
			continue
		if floor.height >= place.y - 4.0 and (found == null or floor.height < found.height):
			found = floor
	return found


## Returns the links that lead from [param from] at [param x] to [param to], the fastest first,
## or nothing. Every link takes up to [param whim] longer by chance, so that it is not always
## the same way. Links in [param avoided] are left out.
func find_route(
	from: Floor, x: float, to: Floor, to_x: float, whim: float, avoided: Array[Link]
) -> Array[Link]:
	var times: Dictionary[Floor, float] = {from: 0.0}
	var places: Dictionary[Floor, float] = {from: x}
	var last: Dictionary[Floor, Link] = {}
	var open: Array[Floor] = [from]
	while not open.is_empty():
		var here: Floor = open[0]
		for floor: Floor in open:
			if times[floor] < times[here]:
				here = floor
		open.erase(here)
		if here == to:
			break
		for link: Link in here.links:
			if avoided.has(link):
				continue
			var begin: float = clampf(places[here], link.start.x, link.start.y)
			var end: float = begin if is_nan(link.end) else link.end
			var time: float = times[here] + absf(begin - places[here]) / _movement.run_speed
			time += link.time * randf_range(1.0, 1.0 + whim)
			if link.to == to:
				time += absf(to_x - end) / _movement.run_speed
			if time < times.get(link.to, INF):
				times[link.to] = time
				places[link.to] = end
				last[link.to] = link
				if not open.has(link.to):
					open.append(link.to)
	var route: Array[Link] = []
	var at: Floor = to
	while last.has(at) and at != from:
		route.push_front(last[at])
		at = last[at].from
	return route


## Returns how far a running jump carries, to a floor [param height] higher.
func jump_width(height: float) -> float:
	var top: float = _movement.jump_height
	if height > top * SURE_HEIGHT:
		return 0.0
	var rise: float = _movement.time_to_apex
	var fall_gravity: float = _movement.base_gravity() * _movement.fall_gravity_scale
	return _movement.run_speed * (rise + sqrt(2.0 * (top - height) / fall_gravity)) * SURE_WIDTH


func _add_floor(box: Rect2, is_one_way: bool) -> void:
	var floor: Floor = Floor.new()
	floor.left = box.position.x
	floor.right = box.end.x
	floor.height = box.position.y
	floor.is_one_way = is_one_way
	floors.append(floor)


func _add_link(
	way: Way, from: Floor, to: Floor, start: Vector2, side: float, end: float, time: float
) -> void:
	if start.x > start.y:
		return
	var link: Link = Link.new()
	link.way = way
	link.from = from
	link.to = to
	link.start = start
	link.side = side
	link.end = end
	link.time = time
	from.links.append(link)


func _link_jump(from: Floor, to: Floor) -> void:
	var up: float = from.height - to.height
	var shared: Vector2 = Vector2(
		maxf(from.left, to.left) + EDGE_ROOM, minf(from.right, to.right) - EDGE_ROOM
	)
	var reach: float = _movement.jump_height * SURE_HEIGHT
	if to.is_one_way and up > 0.0 and up <= reach:
		_add_link(Way.JUMP, from, to, shared, 0.0, NAN, _movement.time_to_apex * 1.5)
	for side: float in [-1.0, 1.0]:
		var near: float = to.left if side > 0.0 else to.right
		var last: float = from.right if side > 0.0 else from.left
		var gap: float = (near - last) * side
		if gap > -EDGE_ROOM and gap < jump_width(up) - EDGE_ROOM * 2.0:
			var brink: float = last - side * 4.0
			_add_link(
				Way.LEAP, from, to, Vector2(brink - 8.0, brink + 8.0), side,
				to.nearest_x(near + side * EDGE_ROOM * 2.0), 0.6
			)
		if up > reach and up <= reach + GRAB_HEIGHT:
			var stand: float = near - side * GRAB_ROOM
			if stand > from.left + EDGE_ROOM and stand < from.right - EDGE_ROOM:
				_add_link(
					Way.GRAB, from, to, Vector2(stand - 6.0, stand + 6.0), side,
					to.nearest_x(near + side * EDGE_ROOM), 0.9
				)


## Adds what a fighter gets to by dropping through [param from] or walking off its ends.
func _link_down(from: Floor) -> void:
	for side: float in [-1.0, 1.0]:
		var end: float = from.right if side > 0.0 else from.left
		var beyond: Vector2 = Vector2(end + side * EDGE_ROOM * 2.0, from.height + 8.0)
		var below: Floor = floor_below(beyond, from)
		if below != null:
			var time: float = _fall_time(below.height - from.height)
			var brink: Vector2 = Vector2(end - 4.0, end + 4.0) - Vector2.ONE * side * 4.0
			_add_link(Way.FALL, from, below, brink, side, below.nearest_x(beyond.x), time)
	if not from.is_one_way:
		return
	var runs: Dictionary[Floor, Vector2] = {}
	var x: float = from.left + EDGE_ROOM
	while x <= from.right - EDGE_ROOM:
		var below: Floor = floor_below(Vector2(x, from.height + 8.0), from)
		if below != null:
			var span: Vector2 = runs.get(below, Vector2(x, x))
			runs[below] = Vector2(minf(span.x, x), maxf(span.y, x))
		x += STEP
	for below: Floor in runs:
		var time: float = 0.2 + _fall_time(below.height - from.height)
		_add_link(Way.DROP, from, below, runs[below], 0.0, NAN, time)


func _link_wall(wall: Rect2) -> void:
	for side: float in [-1.0, 1.0]:
		# Steering to [side] runs into the face on the other side of the wall.
		var face: float = wall.position.x if side > 0.0 else wall.end.x
		var stand: float = face - side * GRAB_ROOM
		var top: Floor = floor_at(Vector2(face + side * EDGE_ROOM, wall.position.y), 16.0)
		if top == null:
			continue
		for from: Floor in floors:
			var up: float = from.height - top.height
			var is_beside: bool = from.height <= wall.end.y + 8.0 and up >= LOWEST_WALL
			if not is_beside or stand < from.left or stand > from.right:
				continue
			if floor_below(Vector2(stand, top.height + 8.0)) != from:
				continue
			_add_link(
				Way.WALL, from, top, Vector2(stand - 14.0, stand + 14.0), side,
				top.nearest_x(face + side * EDGE_ROOM), 0.5 + up / CLIMB_SPEED
			)


func _link_ladder(node: Node) -> void:
	for child: Node in node.get_children():
		var shape: CollisionShape2D = child as CollisionShape2D
		if shape == null or not shape.shape is RectangleShape2D:
			continue
		var place: Rect2 = shape.global_transform * shape.shape.get_rect()
		var x: float = place.get_center().x
		var foot: Floor = floor_at(Vector2(x, place.end.y))
		var top: Floor = floor_at(Vector2(x, place.position.y))
		if foot == null or top == null:
			continue
		var start: Vector2 = Vector2(x - 12.0, x + 12.0)
		var time: float = 0.4 + place.size.y / CLIMB_SPEED
		_add_link(Way.LADDER, foot, top, start, 0.0, top.nearest_x(x), time)


func _fall_time(depth: float) -> float:
	var gravity: float = _movement.base_gravity() * _movement.fall_gravity_scale
	return sqrt(2.0 * clampf(depth, 0.0, DEEPEST) / gravity)
