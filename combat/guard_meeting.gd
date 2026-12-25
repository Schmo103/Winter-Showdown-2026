class_name GuardMeeting
extends RefCounted
## Where a block goes to meet a blow. [FighterBody] says where, and [GuardLayer] brings the weapon
## or the shield there. All of it is plain numbers.

## Seconds the guard takes to go there, and to come back to its stance.
const GOES_IN: float = 0.15
const COMES_BACK_IN: float = 0.2
## How long the guard stays where it caught a blow.
const HOLD: float = 0.1
## How fast it follows a blow that turns out to go elsewhere, in pixels per second.
const FOLLOWS: float = 500.0

## How much of what is left of the way to a blow that is caught it goes in a tick. It gives way like an arm
## does and doesn't jump there.
const GIVES_IN: float = 0.45

## In world space.
var place: Vector2 = Vector2.ZERO
## Way the weapon that comes in points, in world space.
var way: Vector2 = Vector2.RIGHT
## How far the guard is on its way there, from 0 to 1.
var strength: float = 0.0
var hold: float = 0.0
var _is_expected: bool = false
## Where it was caught, while that is held.
var _caught_at: Vector2 = Vector2.ZERO


## Sends the guard toward [param goal], where a blow is about to come in, pointing [param along].
func expect(goal: Vector2, along: Vector2, delta: float) -> void:
	if hold > 0.0:
		return
	_is_expected = true
	way = along
	place = place.move_toward(goal, FOLLOWS * delta) if strength > 0.0 else goal


## Takes the guard to [param point], where it stops a weapon that points [param along], for a
## moment longer than [param pause].
func catch_at(point: Vector2, along: Vector2, pause: float) -> void:
	if strength <= 0.0:
		place = point
	_caught_at = point
	way = along
	hold = pause + HOLD
	_give_in()


func step(delta: float) -> void:
	var is_there: bool = hold > 0.0
	hold = maxf(hold - delta, 0.0)
	if is_there:
		_give_in()
	if _is_expected:
		strength = move_toward(strength, 1.0, delta / GOES_IN)
	elif not is_there:
		strength = move_toward(strength, 0.0, delta / COMES_BACK_IN)
	_is_expected = false


func reset() -> void:
	strength = 0.0
	hold = 0.0


func _give_in() -> void:
	place = place.lerp(_caught_at, GIVES_IN)
	strength = lerpf(strength, 1.0, GIVES_IN)
