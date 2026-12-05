# ABOUTME: The Gate Warden's own tunable numbers on top of BossTuning: front armor, each move's wind-up and reach, and
# ABOUTME: the stun after a wall crash. resources/gate_warden_tuning.tres is chapter 1's boss.
class_name WardenTuning
extends BossTuning

## Damage multiplier for hits on his armored front (rounded up, so every hit does at least 1).
@export var front_damage_scale: float = 0.5
@export_group("Approach")
@export var walk_speed: float = 70.0
## Seconds he walks toward the player between moves.
@export var approach_time: float = 1.0
## He stops walking when the player is this close.
@export var stop_distance: float = 120.0

@export_group("Charge")
@export var charge_windup: float = 0.9
@export var charge_speed: float = 400.0
## A charge that never meets a wall ends after this long.
@export var max_charge_time: float = 4.0
## Seconds he is stunned after charging into a wall.
@export var stun_time: float = 1.6

@export_group("Slam")
@export var slam_windup: float = 0.8
@export var leap_time: float = 0.6
@export var leap_height: float = 140.0
## He never lands closer than this to the arena's walls.
@export var landing_margin: float = 80.0
@export var wave_speed: float = 300.0
## Seconds of rest after landing; in phase two a second wave rolls out partway through.
@export var slam_recover: float = 0.7
@export var second_wave_delay: float = 0.35

@export_group("Sweep")
## He sweeps instead of charging or slamming when the player is this close.
@export var sweep_trigger: float = 180.0
@export var sweep_windup: float = 0.7
@export var sweep_reach: float = 160.0
@export var sweep_active_time: float = 0.25
@export var sweep_recover: float = 0.5
