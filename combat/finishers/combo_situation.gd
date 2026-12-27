class_name ComboSituation
extends RefCounted
## When the finisher of a [WeaponCombo] comes. The strongest ones need more than the two right buttons: their moment
## has to be there as well, or the last button strikes the usual blow.

enum Id {
	## Always.
	ANY,
	## The first blow is struck out of a run or a dash.
	RUNNING,
	## The first blow comes right after a roll.
	ROLLED,
	## The attacker is badly hurt, see [member CombatRules.hurt_below].
	HURT,
	## The opponent is badly hurt.
	THEY_ARE_HURT,
	## The first blow hits someone who was parried, kicked or missed, and can't do anything yet. After a mere block only
	## a light blow comes in time.
	OPEN,
	## The first blow is too far away to touch anyone.
	FAR,
	## The first blow hits someone who is striking.
	STRIKING,
	## The kick at the start breaks a guard.
	GUARD_BROKEN,
	## The block at the start is a parry.
	PARRIED,
}

## What to tell the player, by [enum Id].
const WORDS: PackedStringArray = [
	"",
	"while running at them",
	"right after a roll",
	"when you are below half health",
	"when they are below half health",
	"when they are open",
	"from too far away to hit",
	"as they swing at you",
	"kick through their block",
	"after a perfect block",
]
