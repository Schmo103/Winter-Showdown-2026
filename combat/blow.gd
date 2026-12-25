class_name Blow
extends RefCounted
## One blow that landed: where, how fast and with what.

## What it landed on.
enum On { BODY, SHIELD, WEAPON }

## What became of it.
enum Result { HIT, BLOCKED, PARRIED, BROKE_GUARD }

var on: On = On.BODY
var result: Result = Result.HIT
var attacker: FighterBody
var defender: FighterBody
var clip: ActionClip
var kind: AttackBook.Kind = AttackBook.Kind.THRUST
## See [enum BodyZone.Id].
var zone: int
## Where it landed, in world space, and which way the weapon went there.
var point: Vector2
var direction: Vector2
## Way the weapon points, from the grip to the tip, when a guard stops it.
var along: Vector2 = Vector2.RIGHT
## Way the surface it hit faces.
var normal: Vector2
## Speed of the weapon at that point, compared to the body it hit, in pixels per second.
var speed: float
var cut: float
var stab: float
var blunt: float
## Speed it gives the fighter it hits.
var push: float
## How far it throws them compared to others, see [member WeaponDamage.knockback].
var knockback: float = 1.0
## The only stance that stops it, wherever it lands, or -1 for the one that covers that place.
var stopped_by: int = -1
## How the weapon comes off what it hit: from 0, it stops, to 1, it comes back as fast as it
## came. Below 0 it goes on through. Whoever takes the blow fills this in.
var bounce: float = -1.0
## Whether it met a raised block, and not a weapon that was striking too.
var was_guarded: bool = false


## Returns how straight it went into the surface: 0 along it, 1 head-on.
func directness() -> float:
	return clampf(-direction.dot(normal), 0.0, 1.0)


func total() -> float:
	return cut + stab + blunt
