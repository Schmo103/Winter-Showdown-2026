class_name DragonFire
extends RefCounted
## The fire that a [Dragon] breathes: a stream from its mouth to the ground, and flames where it lands. It draws
## with the painted pictures of the finishers.

## How fast the stream gets longer, how long it can get, and how thick it is where it ends, in pixels.
const SPEED: float = 620.0
const REACH: float = 460.0
const THICK: float = 26.0
const PUFF_SIZES: Vector2 = Vector2(34.0, 120.0)
const FLAME_EVERY: int = 4
const SMOKE_EVERY: int = 9
const FLAME_SIZE: Vector2 = Vector2(46.0, 70.0)

## Where it comes from and where it lands, in world space.
var from: Vector2
var to: Vector2
## Whether it got as far as the ground.
var lands: bool = false

var _effects: FinisherEffects
var _length: float = 0.0
var _ticks: int = 0


func _init(effects: FinisherEffects) -> void:
	_effects = effects


func start() -> void:
	_length = 0.0
	_ticks = 0
	lands = false


## Goes on from [param mouth] toward [param goal] on the ground. Ledges on the way are behind the fighters, so
## they don't stop it.
func step(delta: float, mouth: Vector2, goal: Vector2) -> void:
	_ticks += 1
	_length = minf(_length + SPEED * delta, REACH)
	var way: Vector2 = mouth.direction_to(goal)
	from = mouth
	to = mouth + way * _length
	var whole: float = minf(mouth.distance_to(goal), REACH)
	lands = whole < REACH and _length >= whole
	if lands:
		to = goal
	_puff("fire_puff", way, whole, 1.0)
	if _ticks % SMOKE_EVERY == 0:
		_puff("smoke", way, whole, 0.8)
	if lands and _ticks % FLAME_EVERY == 0:
		_leave_flame()


## Returns whether [param place] is in the stream, give or take [param room] pixels.
func touches(place: Vector2, room: float) -> bool:
	var near: Vector2 = Geometry2D.get_closest_point_to_segment(place, from, to)
	var share: float = from.distance_to(near) / REACH
	return near.distance_to(place) <= room + THICK * lerpf(0.35, 1.0, share)


## Sparks and small flames that come out of the mouth before the fire does.
func kindle(mouth: Vector2, way: Vector2) -> void:
	var puff: FinisherEffects.Thing = FinisherEffects.Thing.new()
	puff.picture = "fire_puff"
	puff.place = mouth
	puff.speed = way.rotated(randf_range(-0.5, 0.5)) * randf_range(40.0, 110.0)
	puff.sizes = Vector2(12.0, 26.0)
	puff.life = 0.28
	puff.angle = randf() * TAU
	_effects.add_thing(puff)


func _puff(picture: String, way: Vector2, whole: float, share: float) -> void:
	var puff: FinisherEffects.Thing = FinisherEffects.Thing.new()
	puff.picture = picture
	puff.place = from
	puff.speed = way.rotated(randf_range(-0.09, 0.09)) * SPEED * randf_range(0.9, 1.05)
	puff.life = maxf(whole / SPEED, 0.12) + randf_range(0.02, 0.1)
	puff.sizes = PUFF_SIZES * share * randf_range(0.85, 1.15)
	puff.angle = randf() * TAU
	puff.turning = randf_range(-3.0, 3.0)
	puff.floor_at = to.y if lands else INF
	_effects.add_thing(puff)


func _leave_flame() -> void:
	var flame: FinisherEffects.Thing = FinisherEffects.Thing.new()
	flame.picture = "flame"
	flame.place = to + Vector2(randf_range(-16.0, 16.0), 3.0)
	flame.life = randf_range(0.45, 0.8)
	flame.rate = 14.0
	flame.grows = 0.1
	flame.shrinks = 0.25
	flame.rises = true
	flame.sizes = Vector2.ONE * randf_range(FLAME_SIZE.x, FLAME_SIZE.y)
	_effects.add_thing(flame)
