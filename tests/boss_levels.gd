# ABOUTME: Test helper for boss levels: skill() reads the skill a boss level's boss teaches, for e2e runs that learn
# ABOUTME: the skills of the chapters before the one they play (beat_boss.gd, play_chapter.gd).
class_name BossLevels
extends RefCounted


## The skill the boss of a boss level teaches: the level is instantiated (not added to the tree) to read its boss's tuning.
static func skill(boss_level: String) -> StringName:
	var level: Node = load(boss_level).instantiate()
	var taught := &""
	for boss: Boss in level.find_children("*", "Boss", true, false):
		taught = boss.tuning.skill
	level.free()
	return taught
