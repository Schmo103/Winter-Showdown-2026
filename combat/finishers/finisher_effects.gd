class_name FinisherEffects
extends Node2D
## Draws the things and the magic of a [FinisherPlay]: pictures that fly, strokes, lightning and chains. All
## places are in world space.


## One picture that moves by itself or stays with something.
class Thing:
	extends RefCounted
	var picture: String
	## By which others find it, see [method FinisherEffects.find_thing].
	var tag: String = ""
	var place: Vector2
	var speed: Vector2 = Vector2.ZERO
	var gravity: float = 0.0
	## Share of the speed that is lost per second, about.
	var drag: float = 0.0
	var angle: float = 0.0
	var turning: float = 0.0
	## See [method FinisherArt.area_of]. It goes from the first to the second.
	var sizes: Vector2 = Vector2.ONE
	var flips: bool = false
	var color: Color = Color.WHITE
	## Seconds until it is there, and how long it stays.
	var delay: float = 0.0
	var life: float = 0.4
	var age: float = 0.0
	## Frames per second of one that repeats, 0 to go through them once.
	var rate: float = 0.0
	## Which frame it keeps showing, or -1.
	var frame: int = -1
	## How long it takes to grow at the start and to shrink or fade at the end.
	var grows: float = 0.0
	var shrinks: float = 0.0
	var fades: float = 0.0
	## It comes up out of the ground instead of growing to all sides.
	var rises: bool = false
	## It bounces on the ground at this height.
	var floor_at: float = INF
	## Return where it is and which way it is turned, instead of its speed.
	var follows: Callable
	var turns_with: Callable
	## How fast it is where [member follows] takes it.
	var flown: Vector2 = Vector2.ZERO

	func step(delta: float) -> void:
		if delay > 0.0:
			delay -= delta
			return
		age += delta
		speed.y += gravity * delta
		speed *= exp(-drag * delta)
		place += speed * delta
		angle += turning * delta
		if follows.is_valid():
			var before: Vector2 = place
			place = follows.call()
			flown = (place - before) / delta if delta > 0.0 else flown
		if turns_with.is_valid():
			angle = turns_with.call()
		if place.y > floor_at and speed.y > 0.0:
			place.y = floor_at
			speed = Vector2(speed.x * 0.4, -speed.y * 0.3)
			turning *= 0.4

	## Nobody was there to stop it: it goes on the way it flew, down to the ground at [param ground].
	func fly_on(ground: float) -> void:
		follows = Callable()
		speed = flown
		gravity = FLIES_ON_GRAVITY
		floor_at = ground
		life = age + FLIES_ON_FOR
		fades = FADES_SOON

	func is_over() -> bool:
		return age >= life


## A stroke of the brush from one place to another. The rear end follows the front.
class Stroke:
	extends RefCounted
	var from: Vector2
	var to: Vector2
	var width: float = 10.0
	var color: Color = Color.WHITE
	var life: float = 0.3
	var age: float = 0.0


## Lightning. It changes all the time.
class Bolt:
	extends RefCounted
	## Return the ends.
	var from: Callable
	var to: Callable
	var width: float = 10.0
	## How far it strays from the straight line.
	var wild: float = 9.0
	var life: float = 0.25
	var delay: float = 0.0
	var age: float = 0.0
	var luck: int = 0


class Chain:
	extends RefCounted
	var from: Callable
	var to: Callable
	var sag: float = 0.0
	var life: float = 1.0
	var age: float = 0.0


## How often lightning changes per second, and how long a piece of it is, in pixels.
const FLICKERS: float = 22.0
const BOLT_PIECE: float = 46.0
const LINK_GAP: float = 5.4
## Where a stroke is in its life when its front has arrived and when its rear starts to follow.
const STROKE_ARRIVES: float = 0.3
const STROKE_FOLLOWS: float = 0.25
const FADES_SOON: float = 0.14
## How long something that missed goes on, and how fast it falls meanwhile.
const FLIES_ON_FOR: float = 0.6
const FLIES_ON_GRAVITY: float = 700.0
## Most that is drawn at once. The oldest go first.
const MOST_THINGS: int = 160

## Pixels per unit of the pictures: big fighters do big magic.
var unit: float = 1.0

var _things: Array[Thing] = []
var _strokes: Array[Stroke] = []
var _bolts: Array[Bolt] = []
var _chains: Array[Chain] = []


func _init() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func add_thing(thing: Thing) -> void:
	if _things.size() >= MOST_THINGS:
		_things.pop_front()
	_things.append(thing)


func add_stroke(stroke: Stroke) -> void:
	_strokes.append(stroke)


func add_bolt(bolt: Bolt) -> void:
	bolt.luck = randi() % 1000
	_bolts.append(bolt)


func add_chain(chain: Chain) -> void:
	_chains.append(chain)


## Returns the first thing called [param tag], or null.
func find_thing(tag: String) -> Thing:
	for thing: Thing in _things:
		if thing.tag == tag:
			return thing
	return null


## Takes everything called [param tag] away.
func remove(tag: String) -> void:
	_things = _things.filter(func(thing: Thing) -> bool: return thing.tag != tag)


func is_empty() -> bool:
	return _things.is_empty() and _strokes.is_empty() and _bolts.is_empty() and _chains.is_empty()


## Lets everything that is there go in a moment, and what was still to come not come at all. If it [param missed],
## what was on its way to them flies past, down to the ground at [param ground].
func fade(missed: bool = false, ground: float = INF) -> void:
	_things = _things.filter(func(thing: Thing) -> bool: return thing.delay <= 0.0)
	for thing: Thing in _things:
		if missed and thing.flown != Vector2.ZERO:
			thing.fly_on(ground)
		elif thing.life - thing.age > FADES_SOON:
			thing.life = thing.age + FADES_SOON
			thing.fades = FADES_SOON
	for chain: Chain in _chains:
		chain.life = minf(chain.life, chain.age + 0.05)


func step(delta: float) -> void:
	for thing: Thing in _things:
		thing.step(delta)
	_things = _things.filter(func(thing: Thing) -> bool: return not thing.is_over())
	for stroke: Stroke in _strokes:
		stroke.age += delta
	_strokes = _strokes.filter(func(stroke: Stroke) -> bool: return stroke.age < stroke.life)
	for bolt: Bolt in _bolts:
		if bolt.delay > 0.0:
			bolt.delay -= delta
		else:
			bolt.age += delta
	_bolts = _bolts.filter(func(bolt: Bolt) -> bool: return bolt.age < bolt.life)
	for chain: Chain in _chains:
		chain.age += delta
	_chains = _chains.filter(func(chain: Chain) -> bool: return chain.age < chain.life)
	queue_redraw()


func _draw() -> void:
	for chain: Chain in _chains:
		_draw_chain(chain)
	for thing: Thing in _things:
		if thing.delay <= 0.0:
			_draw_thing(thing)
	for stroke: Stroke in _strokes:
		_draw_stroke(stroke)
	for bolt: Bolt in _bolts:
		if bolt.delay <= 0.0:
			_draw_bolt(bolt)
	draw_set_transform(Vector2.ZERO)


func _draw_thing(thing: Thing) -> void:
	var share: float = clampf(thing.age / thing.life, 0.0, 1.0)
	var count: int = FinisherArt.count_frames(thing.picture)
	var frame: int = mini(int(share * count), count - 1)
	if thing.frame >= 0:
		frame = thing.frame % count
	elif thing.rate > 0.0:
		frame = int(thing.age * thing.rate) % count
	var left: float = thing.life - thing.age
	var grown: float = 1.0
	if thing.grows > 0.0:
		grown = 1.0 - pow(1.0 - clampf(thing.age / thing.grows, 0.0, 1.0), 3.0)
	if thing.shrinks > 0.0:
		grown *= clampf(left / thing.shrinks, 0.0, 1.0)
	var stretch: Vector2 = Vector2(1.0 if thing.rises else grown, grown)
	if thing.flips:
		stretch.x = -stretch.x
	var color: Color = thing.color
	if thing.fades > 0.0:
		color.a *= clampf(left / thing.fades, 0.0, 1.0)
	var area: Rect2 = FinisherArt.area_of(thing.picture, lerpf(thing.sizes.x, thing.sizes.y, share))
	draw_set_transform(thing.place, thing.angle, stretch * unit)
	_draw_frame(thing.picture, frame, area, color)


func _draw_frame(picture: String, frame: int, area: Rect2, color: Color) -> void:
	var texture: Texture2D = FinisherArt.find(picture)
	var wide: float = float(texture.get_width()) / FinisherArt.count_frames(picture)
	draw_texture_rect_region(
		texture, area, Rect2(frame * wide, 0.0, wide, texture.get_height()), color
	)


func _draw_stroke(stroke: Stroke) -> void:
	var share: float = stroke.age / stroke.life
	var front: float = 1.0 - pow(1.0 - minf(share / STROKE_ARRIVES, 1.0), 2.0)
	var rear: float = pow(clampf((share - STROKE_FOLLOWS) / (1.0 - STROKE_FOLLOWS), 0.0, 1.0), 2.0)
	var from: Vector2 = stroke.from.lerp(stroke.to, rear)
	var to: Vector2 = stroke.from.lerp(stroke.to, maxf(front, rear))
	var length: float = from.distance_to(to)
	if length < 3.0:
		return
	var frame: int = mini(int(share * 4.0), 3)
	var high: float = stroke.width * unit * 3.0
	draw_set_transform((from + to) * 0.5, from.angle_to_point(to))
	_draw_frame(
		"stroke", frame, Rect2(-length * 0.5, -high * 0.5, length, high), stroke.color
	)


## Pieces of painted lightning laid end to end along a line that jumps about.
func _draw_bolt(bolt: Bolt) -> void:
	var luck: RandomNumberGenerator = RandomNumberGenerator.new()
	luck.seed = int(bolt.age * FLICKERS) * 77 + bolt.luck
	var from: Vector2 = bolt.from.call()
	var to: Vector2 = bolt.to.call()
	var pieces: int = maxi(roundi(from.distance_to(to) / (BOLT_PIECE * unit)), 1)
	var aside: Vector2 = from.direction_to(to).orthogonal()
	var high: float = bolt.width * unit * (1.0 - 0.6 * bolt.age / bolt.life)
	var before: Vector2 = from
	for piece: int in range(1, pieces + 1):
		var next: Vector2 = from.lerp(to, float(piece) / pieces)
		if piece < pieces:
			next += aside * luck.randf_range(-1.0, 1.0) * bolt.wild * unit
		var length: float = before.distance_to(next)
		var flips: float = 1.0 if luck.randf() < 0.5 else -1.0
		draw_set_transform((before + next) * 0.5, before.angle_to_point(next), Vector2(1.0, flips))
		_draw_frame(
			"bolt",
			luck.randi() % 5,
			Rect2(-length * 0.51, -high * 0.5, length * 1.02, high),
			Color.WHITE
		)
		before = next


func _draw_chain(chain: Chain) -> void:
	var from: Vector2 = chain.from.call()
	var to: Vector2 = chain.to.call()
	var count: int = maxi(roundi(from.distance_to(to) / (LINK_GAP * unit)), 1)
	var before: Vector2 = from
	for index: int in range(1, count + 1):
		var share: float = float(index) / count
		var next: Vector2 = from.lerp(to, share)
		next.y += chain.sag * unit * 4.0 * share * (1.0 - share)
		draw_set_transform(
			(before + next) * 0.5, before.angle_to_point(next), Vector2.ONE * unit * 0.72
		)
		_draw_frame("link", index % 2, FinisherArt.area_of("link", 1.0), Color.WHITE)
		before = next
