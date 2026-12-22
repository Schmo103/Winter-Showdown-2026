class_name WeaponRecoil
extends RefCounted
## What the weapon of one fighter does by itself after it ran into something: it stops, bounces
## back, or is slowed down on its way through.
##
## It only needs to know where the weapon was, how fast it went and what it met, so it does not
## matter what swings it. Everything it remembers is in the plain variables below and changes
## in [method strike], [method slow] and [method step], so a rollback can store them.
## [RecoilLayer] shows it.
##
## Places are in rig space, where the fighter faces right. Angles are measured from straight
## down toward the front, as in [Pose.HeldPose].

## Damping while the weapon flies back freely.
const FREE_DAMPING: float = 6.0
## Spring that brings it back into the hand's control.
const STIFFNESS: float = 150.0
const DAMPING: float = 21.0
const LARGEST_TURN: float = 1.9
const LARGEST_SHIFT: float = 15.0
const FASTEST_TURN: float = 24.0
const FASTEST_SHIFT: float = 230.0
## A hit nearer to the grip than this does not turn the weapon faster, in character pixels.
const SHORTEST_LEVER: float = 16.0
## Share of what the blade does along its length that the hand gives way to.
const GIVES_WAY: float = 0.6
## Share of a bounce that is left of a weapon that would have slid along the surface.
const BITES: float = 0.3

## How far the weapon is turned out of the way it is held, and how fast that changes.
var turn: float = 0.0
var turn_speed: float = 0.0
## The same for the place of the hand.
var shift: Vector2 = Vector2.ZERO
var shift_speed: Vector2 = Vector2.ZERO
## Seconds of standstill at the moment of the hit.
var wait: float = 0.0
## Seconds that the weapon goes on flying back before the arm pulls it in.
var flight: float = 0.0
## Seconds until the fighter can strike again.
var out_of_control: float = 0.0
## Share of its speed that whatever it goes through takes, and for how long.
var drag: float = 0.0
var drag_time: float = 0.0


func reset() -> void:
	turn = 0.0
	turn_speed = 0.0
	shift = Vector2.ZERO
	shift_speed = Vector2.ZERO
	wait = 0.0
	flight = 0.0
	out_of_control = 0.0
	drag = 0.0
	drag_time = 0.0


## Returns true from a bounce until the fighter can strike again.
func is_stopped() -> bool:
	return out_of_control > 0.0


func is_at_rest() -> bool:
	return turn == 0.0 and turn_speed == 0.0 and shift == Vector2.ZERO and shift_speed == Vector2.ZERO


## Lets a weapon from grip to tip of [param line] bounce off something at [param point].
## [param speed] is how fast that point of it moves and [param normal] the way the surface
## faces. [param turning] and [param grip_speed] are what the weapon was doing until now.
## [param bounce] is 0 if it just stops and 1 if it comes back as fast as it came.
func strike(
	line: PackedVector2Array,
	point: Vector2,
	normal: Vector2,
	speed: Vector2,
	turning: float,
	grip_speed: Vector2,
	bounce: float
) -> void:
	var into: float = speed.dot(normal)
	if into >= 0.0:
		return
	var change: float = -(1.0 + bounce) * into
	turn_speed = clampf(
		turning + _turn_from(line, point, normal * change), -FASTEST_TURN, FASTEST_TURN
	)
	if turn_speed * turning > 0.0:
		# It bites instead of sliding along.
		turn_speed = -turning * bounce * BITES
	# The hand is held up by the same surface.
	var held_up: Vector2 = grip_speed - normal * minf(grip_speed.dot(normal), 0.0)
	var pushed: Vector2 = held_up + _along(line, normal * change) * GIVES_WAY
	shift_speed = pushed.limit_length(FASTEST_SHIFT)


## Knocks the weapon at [param point] with [param push], a change of speed.
func jolt(line: PackedVector2Array, point: Vector2, push: Vector2) -> void:
	turn_speed += _turn_from(line, point, push)
	turn_speed = clampf(turn_speed, -FASTEST_TURN, FASTEST_TURN)
	shift_speed = (shift_speed + _along(line, push) * GIVES_WAY).limit_length(FASTEST_SHIFT)


## Takes [param share] of the weapon's speed for [param seconds].
func slow(share: float, seconds: float) -> void:
	drag = share
	drag_time = seconds


## Moves on by [param delta] seconds. Returns true when the weapon has flown back far enough
## for the arm to pull it in again.
func step(delta: float) -> bool:
	if wait > 0.0:
		wait -= delta
		return false
	drag_time = maxf(drag_time - delta, 0.0)
	var was_flying: bool = flight > 0.0
	flight = maxf(flight - delta, 0.0)
	out_of_control = maxf(out_of_control - delta, 0.0)
	if was_flying:
		turn_speed *= exp(-FREE_DAMPING * delta)
		shift_speed *= exp(-FREE_DAMPING * delta)
	else:
		turn_speed += (-turn * STIFFNESS - turn_speed * DAMPING) * delta
		shift_speed += (-shift * STIFFNESS - shift_speed * DAMPING) * delta
	turn += turn_speed * delta
	if absf(turn) > LARGEST_TURN:
		turn = clampf(turn, -LARGEST_TURN, LARGEST_TURN)
		turn_speed = 0.0
	shift = (shift + shift_speed * delta).limit_length(LARGEST_SHIFT)
	if not was_flying and absf(turn) < 0.003 and absf(turn_speed) < 0.05 and shift.length() < 0.05:
		turn = 0.0
		turn_speed = 0.0
		shift = Vector2.ZERO
		shift_speed = Vector2.ZERO
	return was_flying and flight <= 0.0


## Returns how much of its speed the weapon loses right now, from 0 to 1.
func get_drag() -> float:
	return drag if wait <= 0.0 and drag_time > 0.0 else 0.0


## Returns the angle of [param line] from straight down toward the front.
static func angle_of(line: PackedVector2Array) -> float:
	var way: Vector2 = line[1] - line[0]
	return atan2(way.x, way.y)


func _turn_from(line: PackedVector2Array, point: Vector2, push: Vector2) -> float:
	var angle: float = angle_of(line)
	var lever: float = maxf(line[0].distance_to(point), SHORTEST_LEVER)
	return push.dot(Vector2(cos(angle), -sin(angle))) / lever


func _along(line: PackedVector2Array, push: Vector2) -> Vector2:
	return push.project(line[0].direction_to(line[1]))
