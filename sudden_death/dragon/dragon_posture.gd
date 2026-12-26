class_name DragonPosture
extends RefCounted
## What a dragon does with its body right now. [Dragon] sets it and [DragonFlightLayer] shows it.

## How strongly the wings beat, from 0 (spread and still) to 1.
var beat: float = 0.6
## Beats per second.
var pace: float = 1.3
## How far the wings are folded back, from 0 to 1, as in a dive.
var fold: float = 0.0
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
## How far everything hangs down without strength, from 0 to 1.
var limp: float = 0.0
