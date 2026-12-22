class_name Blow
extends RefCounted
## One blow that landed: where, how fast and with what.

var attacker: FighterBody
var clip: ActionClip
## See [enum BodyZone.Id].
var zone: int
## Where it landed, in world space, and which way the weapon went there.
var point: Vector2
var direction: Vector2
## Speed of the weapon at that point, compared to the body it hit, in pixels per second.
var speed: float
var cut: float
var stab: float
var blunt: float
## Speed it gives the fighter it hits.
var push: float


func total() -> float:
	return cut + stab + blunt
