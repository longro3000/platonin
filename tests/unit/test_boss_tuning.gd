# ABOUTME: Unit tests for BossTuning's strength label, the "Gate Warden +30%" line the HUD and the chapter map show
# ABOUTME: for a boss that has grown tougher from lost runs, including its cap.
extends GutTest

var tuning: BossTuning


func before_each() -> void:
	tuning = BossTuning.new()
	tuning.display_name = "Gate Warden"
	tuning.rage_hp_per_run = 0.1
	tuning.max_rage = 10


func test_rage_shows_as_extra_health_percent() -> void:
	assert_eq(tuning.strength_label(1), "Gate Warden +10%")
	assert_eq(tuning.strength_label(3), "Gate Warden +30%")


func test_rage_past_the_cap_shows_the_cap() -> void:
	assert_eq(tuning.strength_label(25), "Gate Warden +100%")


func test_no_rage_has_no_label() -> void:
	assert_eq(tuning.strength_label(0), "")
