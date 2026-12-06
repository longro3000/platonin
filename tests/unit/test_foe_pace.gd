# ABOUTME: Unit tests for foe pace: a paced copy of a foe's tuning has quicker wind-ups, cooldowns and (for rope ninjas)
# ABOUTME: shorter dazed hangs and rests, leaving the original alone and HP, damage and reach untouched.
extends GutTest


func _samurai() -> EnemyTuning:
	return (load("res://resources/samurai_tuning.tres") as EnemyTuning).duplicate()


func _ninja() -> RopeNinjaTuning:
	return (load("res://resources/rope_ninja_tuning.tres") as RopeNinjaTuning).duplicate()


func test_pacing_scales_wind_up_and_cooldown() -> void:
	var tuning := _samurai()
	var paced := tuning.paced(0.8)
	assert_almost_eq(paced.windup_time, tuning.windup_time * 0.8, 0.0001)
	assert_almost_eq(paced.cooldown, tuning.cooldown * 0.8, 0.0001)


func test_pacing_leaves_health_damage_and_reach_alone() -> void:
	var tuning := _samurai()
	var paced := tuning.paced(0.8)
	assert_eq(paced.max_hp, tuning.max_hp, "sneak slashes still fell a samurai in one hit")
	assert_eq(paced.damage, tuning.damage)
	assert_eq(paced.attack_range, tuning.attack_range)
	assert_eq(paced.sight_range, tuning.sight_range)


func test_pacing_makes_a_copy() -> void:
	var tuning := _samurai()
	var windup := tuning.windup_time
	var paced := tuning.paced(0.5)
	assert_ne(paced, tuning)
	assert_eq(tuning.windup_time, windup, "the shared tuning file is untouched")


func test_a_pace_of_one_changes_nothing() -> void:
	var tuning := _samurai()
	var paced := tuning.paced(1.0)
	assert_eq(paced.windup_time, tuning.windup_time)
	assert_eq(paced.cooldown, tuning.cooldown)


func test_a_paced_rope_ninja_hangs_and_rests_for_less() -> void:
	var tuning := _ninja()
	var paced: RopeNinjaTuning = tuning.paced(0.75)
	assert_true(paced is RopeNinjaTuning)
	assert_almost_eq(paced.windup_time, tuning.windup_time * 0.75, 0.0001)
	assert_almost_eq(paced.hang_time, tuning.hang_time * 0.75, 0.0001)
	assert_almost_eq(paced.rest_time, tuning.rest_time * 0.75, 0.0001)
	assert_eq(paced.swing_time, tuning.swing_time, "the swing itself keeps its speed, so its arc stays the same")
	assert_eq(paced.rope_length, tuning.rope_length)
