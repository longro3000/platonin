# ABOUTME: Unit tests for Pendulum, the swing of a hanging log: angle over time, where the log hangs, and which way
# ABOUTME: it is moving (so a hit knocks Hopmaru along with the swing).
extends GutTest

var swing: Pendulum


func before_each() -> void:
	swing = Pendulum.new(deg_to_rad(60.0), 2.0, 0.0)


func test_starts_hanging_straight_down_swinging_right() -> void:
	assert_almost_eq(swing.angle_at(0.0), 0.0, 0.0001)
	assert_gt(swing.direction_at(0.0), 0.0)


func test_reaches_its_amplitude_a_quarter_period_in() -> void:
	assert_almost_eq(swing.angle_at(0.5), deg_to_rad(60.0), 0.0001)
	assert_almost_eq(swing.angle_at(1.5), -deg_to_rad(60.0), 0.0001)


func test_repeats_every_period() -> void:
	assert_almost_eq(swing.angle_at(0.3), swing.angle_at(2.3), 0.0001)


func test_swings_back_left_on_the_way_back() -> void:
	assert_lt(swing.direction_at(1.0), 0.0)


func test_phase_offsets_the_swing_by_a_fraction_of_the_period() -> void:
	var late := Pendulum.new(deg_to_rad(60.0), 2.0, 0.25)
	assert_almost_eq(late.angle_at(0.0), swing.angle_at(0.5), 0.0001)


func test_log_hangs_rope_length_from_the_anchor() -> void:
	assert_almost_eq(swing.offset_at(0.0, 100.0), Vector2(0, 100), Vector2(0.001, 0.001))
	var swung := swing.offset_at(0.5, 100.0)
	assert_almost_eq(swung.length(), 100.0, 0.001)
	assert_gt(swung.x, 0.0, "a positive angle swings to the right")
