# ABOUTME: Tunable numbers for the temple monk: the EnemyTuning basics (a long glaive's reach, wind-up, pace) plus how
# ABOUTME: long a Hook strike leaves his guard broken. resources/temple_monk_tuning.tres holds the shipped values.
class_name TempleMonkTuning
extends EnemyTuning

## Seconds his guard stays down after a Hook strike: the window for a slash from his front to land.
@export var guard_break_time: float = 1.2
