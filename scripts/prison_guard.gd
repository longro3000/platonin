# ABOUTME: The prison guard: a spearman felled by two katana hits, whose thrust reaches 110px. Guards fight in packs of
# ABOUTME: three: one strikes at a time (GuardPack), they keep their spacing, and when one notices Hopmaru all of them do.
class_name PrisonGuard
extends Enemy

## Pixels between guards standing in a pack's line.
const GUARD_SPACING := 40.0
## A guard stops walking toward a packmate ahead of him who is closer than this, so a chasing pack never bunches up
## (a step is at most a few pixels, so the gap stays above 32px).
const PACK_GAP := 36.0

## Guards with the same pack (all direct children of the same level) take turns and notice Hopmaru together.
@export var pack: StringName = &""
## The way he faces when the level starts (1.0 right, -1.0 left); his patrol sets off that way too.
@export var start_facing: float = -1.0

## Whether he knew where Hopmaru was at the end of his last frame, so he tells his pack only as he notices.
var _knew := false

## His tuning with the guard's own numbers (tuning, typed as his).
var guard_tuning: PrisonGuardTuning:
	get:
		return tuning as PrisonGuardTuning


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


## Hopmaru's melee attacks strike here (Combat.melee_hit). A Hook strike also staggers him; every strike lands as on
## any foe, a sneak attack when he is unaware.
func take_strike(damage: int, from_direction: float, kind: StringName) -> void:
	if kind == &"hook" and not health.is_dead():
		brain.stagger(guard_tuning.hook_stagger_time)
	take_melee_hit(damage, from_direction)


## 1.0 when facing right, -1.0 when facing left.
func facing() -> float:
	return _facing


## Like any foe he stops at a ledge or wall; he also stops short of a packmate just ahead of him.
func _path_blocked(dir: float) -> bool:
	return super._path_blocked(dir) or _packmate_ahead(dir)


func _packmate_ahead(dir: float) -> bool:
	for mate in packmates():
		var ahead := (mate.global_position.x - global_position.x) * dir
		if ahead > 0.0 and ahead < PACK_GAP:
			return true
	return false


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
