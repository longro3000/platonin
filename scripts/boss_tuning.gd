# ABOUTME: Tunable numbers for a boss fight: health and armor, each move's wind-up and reach, the stun after a wall
# ABOUTME: crash, phase two, and how much tougher each lost run makes it. resources/gate_warden_tuning.tres is chapter 1's.
class_name BossTuning
extends Resource

@export var display_name: String = "Gate Warden"
## Shown under the name on the intro card and the health bar.
@export var epithet: String = "Keeper of the Dusk Gate"
@export var max_hp: int = 24
## The skill Hopmaru learns by beating him (see Player.learn_skill), its name and how to use it, for the skill card.
@export var skill: StringName = &"spear_charge"
@export var skill_name: String = "Spear Charge"
@export var skill_how_to: String = "Z then C on the ground: run the spear through every foe in your way"
## Damage multiplier for hits on his armored front (rounded up, so every hit does at least 1).
@export var front_damage_scale: float = 0.5
## Hearts each of his attacks (and touching him) costs.
@export var damage: int = 1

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

@export_group("Phase two")
@export var roar_time: float = 1.0
## Wind-ups are multiplied by this below half health.
@export var phase_two_windup_scale: float = 0.7

@export_group("Lost runs")
## Extra health per lost run, as a fraction of max_hp.
@export var rage_hp_per_run: float = 0.1
## Wind-ups get this fraction shorter per lost run.
@export var rage_windup_per_run: float = 0.03
## Lost runs past this count add nothing more.
@export var max_rage: int = 10


## "Gate Warden +30%": how much more health lost runs gave him (capped at max_rage), or "" with none.
func strength_label(rage: int) -> String:
	var runs := clampi(rage, 0, max_rage)
	if runs == 0:
		return ""
	return "%s +%d%%" % [display_name, roundi(runs * rage_hp_per_run * 100.0)]
