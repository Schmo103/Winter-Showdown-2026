class_name LedFighter
extends RefCounted
## A fighter who is moved by a [FinisherPlay] instead of by their player: where they go, which way they look and
## when their clip goes on.

const GRAVITY: float = 1000.0
## How fast they slow down on the ground, in pixels per second each second, and the share of their speed that is
## left when they come down.
const GROUND_DRAG: float = 950.0
const KEPT_ON_LANDING: float = 0.35
## How far down the ground is looked for under someone who stands or walks, in pixels.
const SNAPS_DOWN: float = 14.0
## A surface that faces up at least this much can be stood on.
const FLOOR: float = 0.6

var body: FighterBody
var character: DamageableCharacter
var mover: FighterController
## The way they look, 1 or -1.
var side: float = 1.0
var speed: Vector2 = Vector2.ZERO
var is_in_air: bool = false
## Seconds that their pose stands still.
var frozen: float = 0.0
## The steps of their clip are this much longer than drawn, or 0 if it does not carry them at all.
var stretch: float = 1.0
## They came down since they were thrown.
var has_landed: bool = false
var is_led: bool = false


func _init(of: FighterBody) -> void:
	body = of
	character = of.character
	mover = of.get_parent() as FighterController
	side = float(character.get_facing())


## Takes them away from their player.
func take(play: FinisherPlay) -> void:
	is_led = true
	if mover.climbing != null and mover.climbing.is_climbing():
		mover.climbing.let_go()
	is_in_air = not mover.is_on_floor()
	body.be_led(play)
	character.auto_animate = false


## Gives them back, with the speed that they have.
func give_back() -> void:
	if not is_led:
		return
	is_led = false
	character.auto_animate = true
	character.visible = true
	character.modulate = Color.WHITE
	character.show_weapon_again()
	character.tint_streak(Color.WHITE)
	mover.z_index = 0
	mover.velocity = speed
	body.be_led(null)


func place() -> Vector2:
	return mover.global_position


## Turns them around at once.
func face(way: float) -> void:
	if way == 0.0:
		return
	side = signf(way)
	character.face_at_once(side)


func play(clip: ActionClip) -> void:
	character.play_action(clip, side)


## Throws them with [param with] pixels per second.
func throw(with: Vector2) -> void:
	speed = with
	is_in_air = is_in_air or with.y < 0.0
	has_landed = false


## Puts them [param way] pixels beside [param from], on the ground there. Returns false, and leaves them where
## they are, if a wall is in the way or there is no ground.
func appear(from: Vector2, way: float, down: float) -> bool:
	var before: Vector2 = mover.global_position
	mover.global_position = from + Vector2(0.0, -2.0)
	var stop: KinematicCollision2D = mover.move_and_collide(Vector2(way, 0.0))
	var is_free: bool = stop == null and mover.move_and_collide(Vector2(0.0, down)) != null
	if not is_free:
		mover.global_position = before
		return false
	speed = Vector2.ZERO
	is_in_air = false
	mover.reset_physics_interpolation()
	character.reset_physics_interpolation()
	return true


## Moves them on by [param delta] seconds, and [param slide] pixels to the side.
func step(delta: float, slide: float = 0.0) -> void:
	if frozen > 0.0:
		frozen -= delta
		return
	var way: Vector2 = Vector2.ZERO
	var flies: bool = character.is_action_airborne()
	if character.is_action_moving_body() and stretch > 0.0:
		way = character.plan_action_velocity(delta) * Vector2(stretch, 1.0)
	if flies:
		mover.move_and_collide(Vector2(way.x * delta + slide, 0.0))
		mover.move_and_collide(Vector2(0.0, way.y * delta))
	else:
		_go(way.x * delta + slide, delta)
	var is_up: bool = is_in_air or flies and not mover.test_move(
		mover.global_transform, Vector2(0.0, 3.0)
	)
	animate(delta, way + speed, is_up)


## Moves them on by [param delta] seconds while something holds them. [method pull] then brings them there.
func hang(delta: float, is_lifted: bool) -> void:
	is_in_air = is_lifted
	if frozen > 0.0:
		frozen -= delta
		return
	# Whoever is slammed down lies on the ground, although they are still held.
	animate(delta, Vector2.ZERO, is_lifted and not mover.test_move(mover.global_transform, Vector2(0.0, 3.0)))


## Brings them [param by] pixels closer to what holds them, up in the air too if [param is_lifted].
func pull(by: Vector2, is_lifted: bool) -> void:
	mover.move_and_collide(Vector2(by.x, 0.0))
	if is_lifted:
		mover.move_and_collide(Vector2(0.0, by.y))
	else:
		_snap_down()
	character.force_update_transform()


func animate(delta: float, velocity: Vector2, is_up: bool) -> void:
	character.motion.set_state(velocity, not is_up, Vector2.UP)
	character.aim = side
	character.animate(delta)


func _go(way: float, delta: float) -> void:
	if is_in_air:
		_fall(way, delta)
		return
	way += speed.x * delta
	speed.x = move_toward(speed.x, 0.0, GROUND_DRAG * delta)
	var from: Vector2 = mover.global_position
	if way != 0.0:
		var stop: KinematicCollision2D = mover.move_and_collide(Vector2(way, 0.0))
		if stop != null and stop.get_normal().y < -FLOOR:
			mover.move_and_collide(stop.get_remainder().slide(stop.get_normal()))
	if _snap_down():
		return
	if way != 0.0 and body.finisher != null and body.finisher.is_led_by(body):
		# They don't walk off an edge.
		mover.global_position = from
		speed.x = 0.0
	else:
		is_in_air = true


func _fall(way: float, delta: float) -> void:
	var before: float = speed.y
	speed.y += GRAVITY * delta
	mover.move_and_collide(Vector2(way + speed.x * delta, 0.0))
	var hit: KinematicCollision2D = mover.move_and_collide(
		Vector2(0.0, (before + speed.y) * 0.5 * delta)
	)
	if hit == null:
		return
	if hit.get_normal().y < -FLOOR:
		is_in_air = false
		has_landed = true
		speed = Vector2(speed.x * KEPT_ON_LANDING, 0.0)
	else:
		speed.y = maxf(speed.y, 0.0)


## Keeps them on the ground right under them. Returns whether there is any.
func _snap_down() -> bool:
	var from: Vector2 = mover.global_position
	if mover.move_and_collide(Vector2(0.0, SNAPS_DOWN)) != null:
		return true
	mover.global_position = from
	return false
