class_name MatchScore
extends RefCounted
## Who won how many rounds, and whether that decides the match.

const NOBODY: int = -1

## Counts from 1. A round that nobody wins is fought again under the same number.
var round_number: int = 1
## By player, counted from 0.
var wins: Array[int] = []
## Rounds it takes to win the match, or 0 if it has no end.
var needed: int = 0


## Starts a match of [param players] over [param best_of] rounds, or one without an end for 0.
## More than two can need more rounds than that until one of them has won most of them.
func _init(best_of: int, players: int) -> void:
	wins.resize(players)
	needed = best_of / 2 + 1 if best_of > 0 else 0


## Gives the round to [param player], or to [constant NOBODY].
func finish_round(player: int) -> void:
	if player == NOBODY:
		return
	wins[player] += 1
	round_number += 1


## Returns who has won the match, or [constant NOBODY] as long as it goes on.
func get_winner() -> int:
	for player: int in wins.size():
		if needed > 0 and wins[player] >= needed:
			return player
	return NOBODY
