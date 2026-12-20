# ABOUTME: Tunable numbers every boss shares: name, health, the skill he teaches, damage, phase two, and how much tougher
# ABOUTME: each lost run makes him. Each boss extends it with its own moves (WardenTuning, StalkerTuning).
class_name BossTuning
extends Resource

@export var display_name: String = "Gate Warden"
## How a sentence refers to him ("the Gate Warden", or just a personal name).
@export var called: String = "the Gate Warden"
## Shown under the name on the intro card and the health bar.
@export var epithet: String = "Keeper of the Dusk Gate"
@export var max_hp: int = 24
## The skill Hopmaru learns by beating him (see Player.learn_skill), its name and how to use it, for the skill card.
@export var skill: StringName = &"spear_charge"
@export var skill_name: String = "Spear Charge"
@export var skill_how_to: String = "{dash} then {slash} on the ground: run the spear through every foe in your way"
## Hearts each of his attacks (and touching him) costs.
@export var damage: int = 1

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
