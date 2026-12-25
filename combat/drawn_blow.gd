class_name DrawnBlow
extends Resource
## A blow that always plays exactly as it is drawn, with the same reach every time. Its own steps carry the
## fighter forward. See [member AttackSet.lights].

@export var clip: ActionClip
## It is a stab with the point and not a cut or a swing.
@export var stabs: bool = false
## When in the clip it lands, in seconds, and how far away the opponent is best then, in character
## pixels.
@export_range(0.0, 5.0, 0.005, "suffix:s") var lands_at: float = 0.6
@export_range(0.0, 200.0, 1.0) var meets_at: float = 76.0
## How far away someone can stand at the most and still be hit, from middle to middle, in character pixels, and
## how high up it lands, in leg lengths above the ground. Measured with combat/tools/measure_blows.gd. The mark
## of [ReachCursor] is there.
@export_range(0.0, 400.0, 1.0) var reach: float = 130.0
@export_range(0.0, 3.0, 0.01) var hits_at: float = 1.2
## How much sooner it strikes when it follows another blow of a combo, as a share of its wind-up.
@export_range(0.2, 1.0, 0.01) var follows_in: float = 0.7
## How hard it hits, compared to a usual blow of its kind.
@export_range(0.2, 2.0, 0.05) var power: float = 1.0
## When a foot stamps on the ground, in seconds, and how much snow that throws up. 0 throws up none.
@export_range(0.0, 5.0, 0.005, "suffix:s") var stamps_at: float = 0.0
@export_range(0, 40) var snow: int = 0


## Returns how far [param played], a copy of the clip, carries the fighter from [param from] to [param to]
## seconds, in hundredths of a leg length.
static func travel(played: ActionClip, from: float, to: float) -> float:
	return _travel_at(played, to) - _travel_at(played, from)


static func _travel_at(played: ActionClip, time: float) -> float:
	var before: ActionKey = null
	for key: ActionKey in played.keys:
		if key.time >= time:
			if before == null:
				return key.travel.x
			var share: float = inverse_lerp(before.time, key.time, time)
			return lerpf(before.travel.x, key.travel.x, share)
		before = key
	return before.travel.x
