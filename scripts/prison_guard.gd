# ABOUTME: The prison guard: a 2 HP spearman whose thrust reaches 110px. Guards fight in packs of three sharing a
# ABOUTME: pack name: one guard per pack strikes at a time (GuardPack), and when one notices Hopmaru the whole pack does.
class_name PrisonGuard
extends Enemy

## Pixels between guards standing in a pack's line.
const GUARD_SPACING := 40.0

## Guards with the same pack (all direct children of the same level) take turns and notice Hopmaru together.
@export var pack: StringName = &""
## The way he faces when the level starts (1.0 right, -1.0 left); his patrol sets off that way too.
@export var start_facing: float = -1.0

## Whether he knew where Hopmaru was at the end of his last frame, so he tells his pack only as he notices.
var _knew := false


func _ready() -> void:
	super._ready()
	_facing = signf(start_facing) if start_facing != 0.0 else -1.0
	# Patrol starts the way he faces: the brain turns its walk away from a blocked direction.
	brain.patrol_blocked(-_facing)


func _physics_process(delta: float) -> void:
	var mates := packmates()
	brain.held = not GuardPack.may_strike(mates.map(func(mate: PrisonGuard) -> EnemyBrain.State:
		return mate.brain.state))
	super._physics_process(delta)
	if health.is_dead():
		return
	var knows := not is_unaware()
	if knows and not _knew:
		for mate in mates:
			mate.brain.alert()
	_knew = knows


## 1.0 when facing right, -1.0 when facing left.
func facing() -> float:
	return _facing


## The living guards beside him in the level who share his pack (not him).
func packmates() -> Array[PrisonGuard]:
	var mates: Array[PrisonGuard] = []
	var parent := get_parent()
	if parent == null:
		return mates
	for sibling in parent.get_children():
		var guard := sibling as PrisonGuard
		if guard and guard != self and guard.pack == pack and not guard.health.is_dead() \
				and not guard.is_queued_for_deletion():
			mates.append(guard)
	return mates
