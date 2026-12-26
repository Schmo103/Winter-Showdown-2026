class_name DragonPosture
extends RefCounted
## What a dragon does with its body right now. [Dragon] sets it and [DragonFlightLayer] shows it.
##
## [method follow] moves it toward another one like on springs, so it swings a little past where it goes and
## never starts or stops at once.

## What [method follow] moves.
const PARTS: Array[StringName] = [
	&"beat", &"fold", &"flare", &"perch", &"jaw", &"stretch", &"coil", &"look", &"reach", &"pitch", &"planted",
	&"crouch", &"lunge", &"tremble", &"limp",
]
## Those that may not swing past 0 or 1, because it would show.
const SHARES: Array[StringName] = [&"fold", &"perch", &"jaw", &"planted", &"tremble", &"limp"]

## How strongly the wings beat, from 0 (gliding) to 1.
var beat: float = 0.6
## Beats per second.
var pace: float = 1.3
## How far the wings are folded back, from 0 to 1, as in a dive.
var fold: float = 0.0
## How far the wings are raised and spread against the air, to brake or to look big.
var flare: float = 0.0
## How far the wings are half folded over its back, to stand on the ground.
var perch: float = 0.0
## How far the mouth is open, from 0 to 1.
var jaw: float = 0.0
## How far the neck is stretched out forward, from 0 (raised) to 1.
var stretch: float = 0.0
## How far the neck is drawn back before a breath or a bite, from 0 to 1.
var coil: float = 0.0
## Way the head looks, in radians below straight ahead.
var look: float = 0.0
## How far the claws reach forward, from 0 (tucked in) to 1.
var reach: float = 0.0
## Turn of the whole body in radians. Positive is nose down.
var pitch: float = 0.0
## How firmly its feet stand on the ground, from 0 (in the air) to 1.
var planted: float = 0.0
## How far the legs give, from 0 to 1.
var crouch: float = 0.0
## How far the body leans forward over its feet, from 0 to 1.
var lunge: float = 0.0
## How much its head shakes, as in a roar.
var tremble: float = 0.0
## How far everything hangs down without strength, from 0 to 1.
var limp: float = 0.0
## How far it has turned around, from 0 to 1. See [DragonTurn].
var turn: float = 0.0

var _speeds: Dictionary[StringName, float] = {}


## Goes on toward [param goal]. [param stiffness] is how fast, and with a [param damping] below 1 it swings.
func follow(goal: DragonPosture, delta: float, stiffness: float, damping: float) -> void:
	pace = lerpf(pace, goal.pace, 1.0 - exp(-6.0 * delta))
	for part: StringName in PARTS:
		var value: float = get(part)
		var speed: float = _speeds.get(part, 0.0)
		speed += (stiffness * stiffness * (goal.get(part) - value) - 2.0 * damping * stiffness * speed) * delta
		value += speed * delta
		if part in SHARES and (value < 0.0 or value > 1.0):
			value = clampf(value, 0.0, 1.0)
			speed = 0.0
		set(part, value)
		_speeds[part] = speed


## Gives [param part] a push of [param speed], from which it swings back.
func push(part: StringName, speed: float) -> void:
	_speeds[part] = _speeds.get(part, 0.0) + speed


## Takes over all of [param other] at once.
func copy(other: DragonPosture) -> void:
	_speeds.clear()
	pace = other.pace
	turn = other.turn
	for part: StringName in PARTS:
		set(part, other.get(part))
