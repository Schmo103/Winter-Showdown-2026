class_name FinisherScore
extends RefCounted
## Which sound of a finisher belongs to which moment of it.
##
## Nothing here is a time. A moment is a cue of the finisher (see [FinisherPlay]): [code]"hit 2"[/code] is its
## second cue "hit", [code]"things:bell 1"[/code] the first one that shows the picture "bell", [code]"show off"[/code]
## the first that hides the attacker, and [code]"catch"[/code] is when it is decided whether it gets them. So if
## the animation changes, the sounds go along.
##
## Each finisher has one or two choices that owen approved. Every layer of one is
## [code][moment, shift in seconds, kind, whether it is wet][/code], and its clip is called
## [code]fin_[/code], the finisher, the choice and its number, such as [code]fin_pinned_b_2[/code].

enum Kind {
	## The clip is loudest at that moment, so it starts before.
	RISES,
	## It starts then.
	STARTS,
	## Something else than a body is hit.
	HITS,
	## A body is hit. Without anyone there it is left out.
	HITS_SOMEONE,
}

const LAYERS: Dictionary[StringName, Array] = {
	&"flash_step": [
		[
			["show off", 0.0, Kind.RISES, false],
			["show off", 0.04, Kind.HITS, false],
			["stroke 2", 0.0, Kind.HITS, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, true],
		],
		[
			["show off", 0.02, Kind.RISES, false],
			["stroke 2", 0.0, Kind.HITS, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, true],
		],
	],
	&"falling_star": [
		[
			["hit 1", -0.02, Kind.RISES, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, false],
		],
		[
			["things 1", 0.0, Kind.STARTS, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, false],
		],
	],
	&"powder_and_steel": [
		[
			["things:pistol 1", 0.31, Kind.HITS, false],
			["things:muzzle 1", 0.0, Kind.HITS, false],
			["things:muzzle 1", 0.04, Kind.HITS, false],
			["hit 2", 0.0, Kind.HITS_SOMEONE, true],
		],
	],
	&"blade_of_three_ghosts": [
		[
			["catch", -0.37, Kind.STARTS, false],
			["catch", -0.27, Kind.STARTS, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, true],
			["hit 2", 0.0, Kind.HITS_SOMEONE, true],
			["hit 3", 0.0, Kind.HITS_SOMEONE, true],
			["hit 4", 0.0, Kind.HITS_SOMEONE, true],
		],
		[
			["catch", -0.37, Kind.STARTS, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, false],
			["hit 2", 0.0, Kind.HITS_SOMEONE, false],
			["hit 3", 0.0, Kind.HITS_SOMEONE, false],
			["hit 4", 0.0, Kind.HITS_SOMEONE, true],
		],
	],
	&"out_of_the_grave": [
		[
			["show off", 0.0, Kind.STARTS, false],
			["show on", 0.0, Kind.HITS, false],
			["show on", 0.0, Kind.HITS, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, true],
		],
		[
			["show off", -0.02, Kind.HITS, false],
			["show on", 0.0, Kind.HITS, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, true],
		],
	],
	&"graveyard": [
		[
			["catch", -0.75, Kind.STARTS, false],
			["things:dust 1", 0.0, Kind.HITS, false],
			["things:blade 1", 0.0, Kind.HITS, false],
			["things:blade 2", 0.0, Kind.HITS, false],
			["things:skewer 1", 0.0, Kind.RISES, false],
			["things:skewer 1", 0.01, Kind.HITS, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, true],
		],
		[
			["catch", -0.75, Kind.STARTS, false],
			["things:blade 1", 0.0, Kind.HITS, false],
			["things:blade 2", 0.0, Kind.HITS, false],
			["things:skewer 1", 0.01, Kind.HITS, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, true],
		],
	],
	&"lightning_step": [
		[
			["bolt 1", 0.0, Kind.HITS, false],
			["bolt 2", 0.0, Kind.HITS, false],
			["bolt 3", 0.0, Kind.HITS, false],
			["bolt 3", 0.0, Kind.HITS, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, true],
			["bolt 8", 0.0, Kind.HITS_SOMEONE, false],
		],
		[
			["bolt 1", 0.0, Kind.HITS, false],
			["bolt 2", 0.0, Kind.HITS, false],
			["bolt 3", 0.0, Kind.HITS, false],
			["bolt 4", 0.0, Kind.HITS, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, true],
			["bolt 8", 0.0, Kind.HITS_SOMEONE, false],
		],
	],
	&"storm_wheel": [
		[
			["weapon off", 0.04, Kind.RISES, false],
			["hit 1", 0.02, Kind.RISES, false],
			["bolt 1", -0.02, Kind.RISES, false],
			["hit 2", 0.0, Kind.RISES, false],
			["weapon on", -0.04, Kind.RISES, false],
			["bolt 1", 0.0, Kind.HITS, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, true],
			["hit 2", 0.0, Kind.HITS_SOMEONE, true],
		],
		[
			["weapon off", 0.0, Kind.STARTS, false],
			["hit 1", -0.04, Kind.RISES, false],
			["bolt 1", 0.0, Kind.RISES, false],
			["weapon on", -0.03, Kind.RISES, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, true],
			["hit 2", 0.0, Kind.HITS_SOMEONE, true],
		],
	],
	&"hook_haul_and_boot": [
		[
			["hit 1", 0.0, Kind.HITS_SOMEONE, true],
			["grab 1", 0.03, Kind.HITS_SOMEONE, true],
			["things:dust 1", 0.0, Kind.HITS_SOMEONE, false],
			["things:dust 2", 0.0, Kind.HITS_SOMEONE, false],
			["hit 2", 0.0, Kind.HITS_SOMEONE, false],
			["hit 2", 0.0, Kind.HITS_SOMEONE, false],
		],
		[
			["hit 1", 0.0, Kind.HITS_SOMEONE, true],
			["grab 1", 0.04, Kind.HITS_SOMEONE, false],
			["hit 2", 0.0, Kind.HITS_SOMEONE, false],
			["hit 2", 0.0, Kind.HITS_SOMEONE, true],
		],
	],
	&"spirit_wolf": [
		[
			["wolf 1", 0.02, Kind.STARTS, false],
			["hit 1", -0.08, Kind.RISES, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, false],
			["hit 1", 0.01, Kind.HITS_SOMEONE, true],
			["things:dust 2", 0.0, Kind.HITS_SOMEONE, false],
			["hit 2", 0.0, Kind.HITS_SOMEONE, true],
			["hit 3", 0.0, Kind.HITS_SOMEONE, true],
			["hit 4", 0.0, Kind.HITS_SOMEONE, false],
		],
		[
			["wolf 1", 0.02, Kind.STARTS, false],
			["wolf 1", 0.02, Kind.STARTS, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, false],
			["hit 1", 0.01, Kind.HITS_SOMEONE, true],
			["things:dust 2", 0.0, Kind.HITS_SOMEONE, false],
			["hit 2", 0.0, Kind.HITS_SOMEONE, true],
			["hit 3", 0.0, Kind.HITS_SOMEONE, true],
			["hit 4", 0.0, Kind.HITS_SOMEONE, false],
		],
	],
	&"boulder_batter": [
		[
			["things:dust 1", 0.0, Kind.HITS, false],
			["stroke 1", 0.0, Kind.HITS, false],
			["hit 1", -0.02, Kind.RISES, false],
			["hit 1", 0.0, Kind.HITS, false],
			["hit 1", 0.01, Kind.HITS, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, false],
		],
		[
			["things:dust 1", 0.0, Kind.HITS, false],
			["stroke 1", 0.0, Kind.HITS, false],
			["stroke 1", 0.0, Kind.HITS, false],
			["hit 1", 0.0, Kind.HITS, false],
		],
	],
	&"choke_slam": [
		[
			["hit 1", 0.0, Kind.HITS_SOMEONE, false],
			["grab 1", 0.15, Kind.HITS_SOMEONE, false],
			["hit 2", 0.0, Kind.HITS_SOMEONE, false],
			["hit 2", 0.0, Kind.HITS, false],
			["hit 2", 0.01, Kind.HITS, false],
		],
		[
			["hit 1", 0.0, Kind.HITS_SOMEONE, true],
			["hit 2", -0.03, Kind.RISES, false],
			["hit 2", 0.0, Kind.HITS_SOMEONE, false],
			["hit 2", 0.0, Kind.HITS, false],
		],
	],
	&"wisp_storm": [
		[
			["things:flame 1", 0.0, Kind.STARTS, false],
			["things:flame 1", 0.28, Kind.STARTS, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, false],
			["hit 2", 0.0, Kind.HITS_SOMEONE, false],
			["hit 3", 0.0, Kind.HITS_SOMEONE, false],
			["hit 4", 0.0, Kind.HITS_SOMEONE, false],
			["hit 5", 0.0, Kind.HITS_SOMEONE, false],
		],
		[
			["things:flame 1", 0.0, Kind.STARTS, false],
			["things:flame 1", 0.1, Kind.STARTS, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, false],
			["hit 2", 0.0, Kind.HITS_SOMEONE, false],
			["hit 3", 0.0, Kind.HITS_SOMEONE, false],
			["hit 4", 0.0, Kind.HITS_SOMEONE, false],
			["hit 5", 0.0, Kind.HITS_SOMEONE, false],
		],
	],
	&"lanterns_breath": [
		[
			["stream 1", -0.01, Kind.STARTS, false],
			["stream 1", -0.01, Kind.STARTS, false],
		],
		[
			["stream 1", -0.01, Kind.STARTS, false],
		],
	],
	&"mountain_breaker": [
		[
			["things:dust 1", 0.0, Kind.HITS, false],
			["things:dust 1", 0.0, Kind.HITS, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, false],
		],
		[
			["things:dust 1", 0.0, Kind.HITS, false],
			["things:dust 1", 0.0, Kind.HITS, false],
			["things:stone 1", 0.0, Kind.HITS, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, false],
		],
	],
	&"kings_judgement": [
		[
			["hit 1", -0.02, Kind.RISES, false],
			["hit 1", 0.0, Kind.HITS, false],
			["hit 1", 0.01, Kind.HITS, false],
		],
		[
			["hit 1", -0.02, Kind.RISES, false],
			["hit 1", 0.0, Kind.HITS, false],
			["hit 1", 0.0, Kind.HITS, false],
		],
	],
	&"vault_kick": [
		[
			["things:dust 1", 0.0, Kind.HITS, false],
			["hit 1", -0.05, Kind.RISES, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, false],
		],
		[
			["things:dust 1", 0.03, Kind.RISES, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, false],
		],
	],
	&"pinned": [
		[
			["weapon off", 0.02, Kind.RISES, false],
			["weapon off", 0.0, Kind.HITS, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, true],
			["hit 1", 0.0, Kind.HITS_SOMEONE, true],
			["hit 1", 0.02, Kind.HITS_SOMEONE, false],
			["hit 2", 0.0, Kind.HITS_SOMEONE, false],
			["hit 3", 0.0, Kind.HITS_SOMEONE, true],
		],
		[
			["weapon off", 0.02, Kind.RISES, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, true],
			["hit 1", 0.0, Kind.HITS_SOMEONE, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, false],
			["hit 2", 0.0, Kind.HITS_SOMEONE, false],
			["hit 3", 0.0, Kind.HITS_SOMEONE, true],
		],
	],
	&"reapers_pull": [
		[
			["hit 1", -0.3, Kind.STARTS, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, true],
			["grab 1", 0.03, Kind.HITS_SOMEONE, true],
			["hit 2", 0.0, Kind.HITS_SOMEONE, true],
			["hit 2", 0.0, Kind.HITS_SOMEONE, true],
		],
		[
			["hit 1", -0.3, Kind.STARTS, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, true],
			["hit 2", 0.0, Kind.HITS_SOMEONE, true],
		],
	],
	&"death_at_your_back": [
		[
			["things:smoke 1", 0.0, Kind.STARTS, false],
			["things:smoke 1", 0.0, Kind.STARTS, false],
			["appear 1", 0.02, Kind.HITS, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, true],
			["hit 2", 0.0, Kind.HITS_SOMEONE, true],
		],
	],
	&"leg_snare": [
		[
			["things:flail_ball 1", 0.0, Kind.STARTS, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, false],
			["throw 1", 0.02, Kind.HITS_SOMEONE, false],
			["hit 2", 0.0, Kind.HITS_SOMEONE, false],
		],
		[
			["things:flail_ball 1", 0.0, Kind.STARTS, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, false],
			["hit 2", 0.0, Kind.HITS_SOMEONE, false],
		],
	],
	&"death_knell": [
		[
			["freeze 1", 0.0, Kind.HITS, false],
			["hit 1", 0.0, Kind.HITS, false],
			["hit 1", 0.0, Kind.HITS, false],
			["hit 1", 0.0, Kind.HITS, false],
			["hit 2", 0.0, Kind.HITS_SOMEONE, false],
		],
		[
			["freeze 1", 0.0, Kind.HITS, false],
			["hit 1", 0.0, Kind.HITS, false],
			["hit 1", 0.0, Kind.HITS, false],
			["hit 1", 0.0, Kind.HITS_SOMEONE, false],
			["hit 2", 0.0, Kind.HITS_SOMEONE, false],
		],
	],
	&"frost_palm": [
		[
			["things:orb 1", 0.0, Kind.STARTS, false],
			["hit 1", 0.0, Kind.HITS, false],
			["hit 2", 0.0, Kind.HITS, false],
			["hit 2", 0.0, Kind.HITS, false],
		],
		[
			["things:orb 1", 0.0, Kind.STARTS, false],
			["hit 1", 0.0, Kind.HITS, false],
			["hit 2", 0.0, Kind.HITS, false],
			["hit 2", 0.0, Kind.HITS, false],
		],
	],
	&"hundred_fists": [
		[
			["hit 1", 0.0, Kind.HITS_SOMEONE, false],
			["hit 2", 0.0, Kind.HITS_SOMEONE, false],
			["hit 3", 0.0, Kind.HITS_SOMEONE, false],
			["hit 4", 0.0, Kind.HITS_SOMEONE, false],
			["hit 5", 0.0, Kind.HITS_SOMEONE, false],
			["hit 6", 0.0, Kind.HITS_SOMEONE, false],
			["hit 7", 0.0, Kind.HITS_SOMEONE, false],
			["hit 7", 0.0, Kind.HITS_SOMEONE, false],
		],
		[
			["hit 1", 0.0, Kind.HITS_SOMEONE, false],
			["hit 2", 0.0, Kind.HITS_SOMEONE, false],
			["hit 3", 0.0, Kind.HITS_SOMEONE, false],
			["hit 4", 0.0, Kind.HITS_SOMEONE, false],
			["hit 5", 0.0, Kind.HITS_SOMEONE, false],
			["hit 6", 0.0, Kind.HITS_SOMEONE, false],
			["hit 7", 0.0, Kind.HITS_SOMEONE, false],
			["hit 1", -0.05, Kind.RISES, false],
			["hit 3", -0.05, Kind.RISES, false],
			["hit 5", -0.05, Kind.RISES, false],
			["hit 7", -0.05, Kind.RISES, false],
		],
	],
}
