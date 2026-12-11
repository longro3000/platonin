# ABOUTME: The prison guards' turn rule: a guard may wind up only while none of his living packmates is winding up,
# ABOUTME: thrusting or recovering, so one guard per pack attacks at a time. Pure logic, unit tested.
class_name GuardPack
extends RefCounted

const BUSY := [EnemyBrain.State.WINDUP, EnemyBrain.State.ATTACK, EnemyBrain.State.RECOVER]


## states holds the EnemyBrain.State of each living packmate other than the guard asking. True when none of them
## holds the pack's turn.
static func may_strike(states: Array) -> bool:
	for state in states:
		if state in BUSY:
			return false
	return true
