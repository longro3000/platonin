# ABOUTME: Picks which arena ledge a Super Guard charge into a wall strikes: Hopmaru's own ledge when it is on that
# ABOUTME: wall, else the lowest-index intact breakable ledge there, else none. Pure, so it is tested without scenes.
class_name LedgeBreaks
extends RefCounted


## Parallel arrays describe the ledges (wall side -1/1, CrackingLedge.State, unbreakable). player_ledge is the index of
## the ledge Hopmaru stands on, or -1. Returns the index of the ledge struck, or -1 when none can break.
static func pick(sides: Array[int], states: Array[int], unbreakable: Array[bool], struck_side: int,
		player_ledge: int) -> int:
	if player_ledge >= 0 and _can_break(sides, states, unbreakable, player_ledge, struck_side):
		return player_ledge
	for i in sides.size():
		if _can_break(sides, states, unbreakable, i, struck_side):
			return i
	return -1


static func _can_break(sides: Array[int], states: Array[int], unbreakable: Array[bool], index: int,
		struck_side: int) -> bool:
	return sides[index] == struck_side and not unbreakable[index] and states[index] != CrackingLedge.State.CRUMBLED
