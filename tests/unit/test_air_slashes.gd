# ABOUTME: Unit tests for AirSlashes, which limits spin slashes per stay in the air: 1 right away,
# ABOUTME: a 2nd once airborne long enough, never more, and a fresh count after landing.
extends GutTest

const DT := 1.0 / 60.0

var tuning: CombatTuning
var air: AirSlashes


func before_each() -> void:
	tuning = CombatTuning.new()
	tuning.air_slash_unlock_time = 0.4
	tuning.max_air_slashes = 2
	air = AirSlashes.new(tuning)


func _fly(seconds: float) -> void:
	var t := 0.0
	while t < seconds - 0.0001:
		air.tick(DT, false)
		t += DT


func test_cannot_air_slash_on_the_ground() -> void:
	air.tick(DT, true)
	assert_false(air.try_use())


func test_one_air_slash_right_after_takeoff() -> void:
	_fly(DT)
	assert_true(air.try_use())


func test_short_hop_allows_only_one() -> void:
	_fly(0.05)
	assert_true(air.try_use())
	_fly(0.3)  # 0.35s airborne
	assert_false(air.try_use())


func test_second_unlocks_after_enough_airtime() -> void:
	_fly(0.05)
	assert_true(air.try_use())
	_fly(0.4)  # 0.45s airborne
	assert_true(air.try_use())


func test_never_more_than_two() -> void:
	_fly(0.05)
	air.try_use()
	_fly(0.5)
	air.try_use()
	_fly(2.0)
	assert_false(air.try_use())


func test_unused_slashes_do_not_stack_beyond_the_max() -> void:
	_fly(3.0)
	assert_true(air.try_use())
	assert_true(air.try_use())
	assert_false(air.try_use())


func test_allowed_count_grows_with_airtime() -> void:
	_fly(DT)
	assert_eq(air.allowed(), 1)
	_fly(0.4)
	assert_eq(air.allowed(), 2)


func test_landing_resets_the_count() -> void:
	_fly(0.05)
	air.try_use()
	air.tick(DT, true)
	_fly(DT)
	assert_true(air.try_use(), "a fresh jump gets a fresh air slash")


func test_landing_resets_the_airtime() -> void:
	_fly(1.0)
	air.tick(DT, true)
	_fly(0.05)
	assert_eq(air.allowed(), 1)


func test_can_use_does_not_spend() -> void:
	_fly(0.05)
	assert_true(air.can_use())
	assert_true(air.can_use())
	assert_true(air.try_use())
	assert_false(air.can_use())
