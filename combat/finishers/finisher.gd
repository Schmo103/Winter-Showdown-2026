class_name Finisher
extends Resource
## The signature attack at the end of a combo: a little scene for two, in which the attacker teleports, grabs,
## throws or calls something. [FinisherPlay] plays it on the two fighters.
##
## Until [member catches_at] the opponent can still block, roll or walk out of it. From then on it has them, and
## what happens is as drawn.
##
## All distances are in pixels for the fighter it was drawn on, who has a leg [member drawn_leg] long. Others get
## them in their own size.

## Its name, which shows when it lands and in the lists of moves.
@export var title: String = ""
## What the attacker does first. Other clips follow in the [member cues].
@export var clip: ActionClip
## The combo goes over into the clip at this moment, see [method ComboLink.draw_into].
@export_range(0.0, 2.0, 0.005, "suffix:s") var joins_at: float = 0.14
## When it is decided whether it gets the opponent, and how much faster than drawn it plays until then.
@export_range(0.0, 5.0, 0.005, "suffix:s") var catches_at: float = 0.6
@export_range(0.5, 3.0, 0.05) var hurry: float = 1.0
## Until this moment someone who was stunned stays so. Then they come to, in time to block or dodge. 0 leaves
## them stunned.
@export_range(0.0, 5.0, 0.005, "suffix:s") var frees_at: float = 0.0
## When the attacker is free again.
@export_range(0.0, 6.0, 0.005, "suffix:s") var ends_at: float = 2.0
## How far away the opponent stands best when it starts, from middle to middle.
@export_range(0.0, 400.0, 1.0) var starts_at: float = 100.0
## The furthest away that it gets them from.
@export_range(0.0, 600.0, 1.0) var reach: float = 150.0
## It flies to them or appears beside them. Otherwise the attacker's own steps have to bring it there, and they
## get longer or shorter for that.
@export var finds_them: bool = false
## Whoever is this high above the attacker has jumped over it, in pixels. 0 is higher than anyone jumps.
@export_range(0.0, 200.0, 1.0) var jumped_at: float = 0.0
## It is thrown, shot or called, so it also comes if the steps before it touched nothing. Then it does less, see
## [member CombatRules.free_finisher_damage]. All others need the hits and someone to get hold of.
@export var comes_freely: bool = false
## Which part of the body it goes for first, see [enum BodyZone.Id].
@export var zone: int = 1
## The attacker is behind them when it gets them.
@export var from_behind: bool = false
## The streak of the weapon is that of a stab.
@export var stabs: bool = false
## How hard it hits, compared to others.
@export_range(0.2, 2.0, 0.01) var power: float = 1.0
@export var drawn_leg: float = 48.5
## Everything that happens, in order of time.
@export var cues: Array[FinisherCue] = []


## Returns every clip that the attacker plays in it.
func get_clips() -> Array[ActionClip]:
	var clips: Array[ActionClip] = [clip]
	for cue: FinisherCue in cues:
		if cue.act == &"play" and cue.settings.get("who", "a") == "a":
			clips.append(cue.settings.clip)
	return clips
