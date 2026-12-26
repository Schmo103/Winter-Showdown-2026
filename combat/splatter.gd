class_name Splatter
extends Node2D
## Blood, sparks and splinters, and the stains that blood leaves. Put one in the level.
##
## Only for show. How much there can be at once is fixed, and what lands is worked out once,
## when a drop starts, so a big mess costs no more than a small one.

## Emitted when a drop of blood arrives on the ground.
signal landed(place: Vector2)


class Drop:
	extends RefCounted
	var place: Vector2
	var speed: Vector2
	var left: float
	var width: float
	var color: Color
	## Where it lands, or [constant Vector2.INF].
	var landing: Vector2 = Vector2.INF


const GROUP: StringName = &"splatter"
const GROUND_MASK: int = 1
const GRAVITY: float = 1100.0
const MOST_DROPS: int = 220
## Stains are drawn in sheets. Only the newest sheet is drawn again when one is added, and the
## oldest is wiped when all are full.
const SHEETS: int = 6
const STAINS_PER_SHEET: int = 30
const BLOOD: Array[Color] = [
	Color(0.47, 0.05, 0.06), Color(0.36, 0.03, 0.05), Color(0.6, 0.09, 0.08)
]
const STAIN: Color = Color(0.36, 0.035, 0.05, 0.92)
const INK: Color = Color(0.09, 0.01, 0.02)
const DUST: Array[Color] = [Color(0.78, 0.8, 0.84), Color(0.6, 0.62, 0.68), Color(0.42, 0.43, 0.5)]
const BONE: Array[Color] = [Color(0.86, 0.81, 0.68), Color(0.68, 0.61, 0.48), Color(0.45, 0.39, 0.32)]
const SPARK: Array[Color] = [Color(1.0, 0.86, 0.55), Color(1.0, 0.68, 0.3), Color(0.95, 0.95, 0.9)]
## Pieces of its way that a drop is followed along to find where it lands.
const LOOK_AHEAD: int = 5
const LOOK_TIME: float = 0.18

var _drops: Array[Drop] = []
var _sheets: Array[Node2D] = []
## The stains on each sheet: outlines to fill.
var _stains: Array[Array] = []
var _sheet: int = 0


static func find(node: Node) -> Splatter:
	return node.get_tree().get_first_node_in_group(GROUP) as Splatter


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(Gore.GROUP)
	z_index = 2
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for index: int in SHEETS:
		var sheet: Node2D = Node2D.new()
		sheet.z_index = -3
		_stains.append([])
		sheet.draw.connect(_draw_sheet.bind(index))
		add_child(sheet)
		_sheets.append(sheet)


## Throws [param count] drops of blood from [param place], about as fast as [param speed].
## [param spread] is how far they stray from its direction, in radians. Does nothing for players who
## want no blood.
func bleed(place: Vector2, speed: Vector2, count: int, spread: float, width: float = 1.6) -> void:
	if not Gore.has_blood():
		return
	for index: int in count:
		var drop: Drop = _throw(place, speed, spread, 0.9)
		drop.width = width * randf_range(0.55, 1.5)
		drop.color = BLOOD.pick_random()
		_find_landing(drop)


## Sparks off metal.
func spark(place: Vector2, speed: Vector2, count: int) -> void:
	for index: int in count:
		var drop: Drop = _throw(place, speed, 0.8, randf_range(0.08, 0.24))
		drop.width = randf_range(0.6, 1.3)
		drop.color = SPARK.pick_random()


## Dust knocked out of clothes, which shows a hit where there is no blood.
func puff(place: Vector2, speed: Vector2, count: int) -> void:
	for index: int in count:
		var drop: Drop = _throw(place, speed, 1.4, randf_range(0.1, 0.26))
		drop.width = randf_range(0.9, 2.0)
		drop.color = DUST.pick_random()


## Chips knocked off a bone.
func chip(place: Vector2, speed: Vector2, count: int) -> void:
	for index: int in count:
		var drop: Drop = _throw(place, speed, 1.1, randf_range(0.16, 0.4))
		drop.width = randf_range(1.1, 2.4)
		drop.color = BONE.pick_random()


## See [constant Gore.GROUP].
func follow_gore() -> void:
	if not Gore.has_blood():
		clear()


func clear() -> void:
	_drops.clear()
	for index: int in SHEETS:
		_stains[index].clear()
		_sheets[index].queue_redraw()
	queue_redraw()


## Leaves a stain [param width] wide on the ground at [param place].
func stain(place: Vector2, width: float) -> void:
	if _stains[_sheet].size() >= STAINS_PER_SHEET:
		_sheet = (_sheet + 1) % SHEETS
		_stains[_sheet].clear()
	var outline: PackedVector2Array = []
	for step: int in 9:
		var out: Vector2 = Vector2.from_angle(TAU * step / 9.0) * randf_range(0.7, 1.25)
		# Seen from the side, so it is flat.
		outline.append(place + Vector2(out.x * width, out.y * minf(width * 0.3, 2.2) + 0.8))
	_stains[_sheet].append(outline)
	_sheets[_sheet].queue_redraw()


func _throw(place: Vector2, speed: Vector2, spread: float, life: float) -> Drop:
	if _drops.size() >= MOST_DROPS:
		_drops.pop_front()
	var drop: Drop = Drop.new()
	drop.place = place + Vector2(randf_range(-1.5, 1.5), randf_range(-1.5, 1.5))
	drop.speed = speed.rotated(randfn(0.0, spread * 0.5)) * randf_range(0.25, 1.15)
	drop.left = life
	_drops.append(drop)
	return drop


func _find_landing(drop: Drop) -> void:
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var from: Vector2 = drop.place
	for step: int in range(1, LOOK_AHEAD + 1):
		var time: float = step * LOOK_TIME
		var to: Vector2 = drop.place + drop.speed * time
		to.y += GRAVITY * time * time * 0.5
		var ray: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
			from, to, GROUND_MASK
		)
		var hit: Dictionary = space.intersect_ray(ray)
		# From below, drops go through a platform like everything else.
		var is_through: bool = (
			not hit.is_empty() and (hit["normal"] as Vector2).y > -0.5 and ClimbFinder.is_one_way(hit)
		)
		if not hit.is_empty() and not is_through:
			var share: float = from.distance_to(hit["position"]) / maxf(from.distance_to(to), 0.001)
			drop.left = time - LOOK_TIME * (1.0 - share)
			if (hit["normal"] as Vector2).y < -0.5:
				drop.landing = hit["position"]
			return
		from = to


func _physics_process(delta: float) -> void:
	if _drops.is_empty():
		return
	var flying: Array[Drop] = []
	for drop: Drop in _drops:
		drop.left -= delta
		if drop.left > 0.0:
			drop.speed.y += GRAVITY * delta
			drop.place += drop.speed * delta
			flying.append(drop)
		elif drop.landing != Vector2.INF:
			stain(drop.landing, drop.width * randf_range(1.2, 2.6))
			landed.emit(drop.landing)
	_drops = flying
	queue_redraw()


func _draw() -> void:
	for drop: Drop in _drops:
		var tail: Vector2 = -(drop.speed * 0.02).limit_length(11.0 * drop.width)
		var side: Vector2 = tail.normalized().orthogonal() * drop.width * 0.5
		if drop.landing != Vector2.INF:
			_draw_streak(drop.place, tail * 1.15, side * 1.7, INK)
		_draw_streak(drop.place, tail, side, drop.color)


## Draws a drop with a round head at [param head] that runs out into a point.
func _draw_streak(head: Vector2, tail: Vector2, side: Vector2, color: Color) -> void:
	var front: Vector2 = head - tail.normalized() * side.length()
	var corners: PackedVector2Array = [front, head + side, head + tail, head - side]
	draw_primitive(corners, [color, color, color, color], [])


func _draw_sheet(index: int) -> void:
	for outline: PackedVector2Array in _stains[index]:
		_sheets[index].draw_colored_polygon(outline, STAIN)
