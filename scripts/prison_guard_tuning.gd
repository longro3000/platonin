# ABOUTME: Tunable numbers for the prison guard: the EnemyTuning basics (a spear's reach, wind-up, pace) plus how long
# ABOUTME: a Hook strike staggers him. resources/prison_guard_tuning.tres holds the shipped values.
class_name PrisonGuardTuning
extends EnemyTuning

## Seconds a Hook strike staggers him (EnemyBrain.stagger): his spear stays down while Hopmaru closes in to slash.
@export var hook_stagger_time: float = 1.0
