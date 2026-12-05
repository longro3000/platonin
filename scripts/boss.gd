# ABOUTME: What every boss offers its BossArena: tuning, health, the health / phase / defeat signals, and prepare and
# ABOUTME: start_fight, which each boss (GateWarden, RoofStalker) overrides with its own brain and moves.
class_name Boss
extends CharacterBody2D

signal health_changed(hp: int, max_hp: int)
## Emitted with 2 when half health sends him into phase two.
signal phase_changed(phase: int)
signal defeated

## Phase two starts once a boss's health falls to this fraction of its maximum.
const PHASE_TWO_AT := 0.5

@export var tuning: BossTuning

var health: Health


## Sets how many lost runs he has to answer for and the arena's walls. Called before the fight.
func prepare(_rage: int, _arena_left: float, _arena_right: float) -> void:
	push_error("%s must override Boss.prepare" % name)


## Ends his wait: the fight is on.
func start_fight() -> void:
	push_error("%s must override Boss.start_fight" % name)


## 1.0 facing right, -1.0 facing left.
func facing() -> float:
	return 1.0
