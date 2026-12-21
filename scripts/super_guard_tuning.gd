# ABOUTME: The Super Guard's own tunable numbers on top of BossTuning: walk, the telegraphed charge and wall stun,
# ABOUTME: the spear thrust, stagger time and shuriken damage. resources/super_guard_tuning.tres is the 4-8 semi-boss.
class_name SuperGuardTuning
extends BossTuning


func _init() -> void:
	display_name = "Super Guard"
	called = "the Super Guard"
	epithet = "Warden of the Deep Cells"
	max_hp = 16
	skill = &""
	skill_name = ""
	skill_how_to = ""


@export_group("Walk")
@export var walk_speed: float = 90.0
## Seconds he walks toward the player between moves.
@export var walk_time: float = 1.0
## He stops walking when the player is this close.
@export var stop_distance: float = 40.0

@export_group("Charge")
@export var charge_windup: float = 0.9
@export var charge_speed: float = 380.0
## A charge that never meets a wall ends after this long.
@export var max_charge_time: float = 3.0
## Seconds he is stunned after charging into a wall.
@export var wall_stun_time: float = 1.8
## Hearts his charge costs: it hits harder than a thrust, which costs the shared damage.
@export var charge_damage: int = 2

@export_group("Thrust")
## He thrusts instead of charging when the player on the floor is closer than this.
@export var thrust_trigger: float = 150.0
@export var thrust_windup: float = 0.6
## Longer than the katana's reach.
@export var thrust_reach: float = 140.0
@export var thrust_active_time: float = 0.25
@export var thrust_recover: float = 0.6

@export_group("Hits taken")
## Seconds a hook from above leaves him staggered.
@export var stagger_time: float = 1.0
## Hearts a shuriken takes off him.
@export var shuriken_damage: int = 1
