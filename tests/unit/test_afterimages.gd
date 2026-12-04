# ABOUTME: Unit tests for Afterimages, the timing of the dash shadow trail: one shadow the moment a dash starts,
# ABOUTME: then one every spawn interval while dashing, none otherwise, and how a shadow fades over its life.
extends GutTest

const DT := 1.0 / 60.0
const INTERVAL := 0.05
const LIFE := 0.2

var trail: Afterimages


func before_each() -> void:
	trail = Afterimages.new(INTERVAL, LIFE)


func _spawns_over(seconds: float, dashing: bool) -> int:
	var count := 0
	var t := 0.0
	while t < seconds - 0.0001:
		if trail.tick(DT, dashing):
			count += 1
		t += DT
	return count


func test_no_shadows_without_a_dash() -> void:
	assert_eq(_spawns_over(1.0, false), 0)


func test_a_shadow_drops_the_moment_a_dash_starts() -> void:
	assert_true(trail.tick(DT, true))


func test_then_one_shadow_per_interval_while_dashing() -> void:
	trail.tick(DT, true)
	var spawned := _spawns_over(0.5, true)
	assert_between(spawned, int(0.5 / INTERVAL) - 1, int(0.5 / INTERVAL) + 1)


func test_at_most_one_shadow_per_frame_even_on_a_long_frame() -> void:
	trail.tick(DT, true)
	assert_true(trail.tick(INTERVAL * 5.0, true))
	assert_false(trail.tick(0.0, true))


func test_a_new_dash_drops_a_shadow_right_away() -> void:
	trail.tick(DT, true)
	trail.tick(DT, false)
	assert_true(trail.tick(DT, true))


func test_shadows_fade_from_start_alpha_to_nothing_over_their_life() -> void:
	assert_eq(Afterimages.alpha_at(0.0, LIFE, 0.8), 0.8)
	assert_almost_eq(Afterimages.alpha_at(LIFE / 2.0, LIFE, 0.8), 0.4, 0.001)
	assert_eq(Afterimages.alpha_at(LIFE, LIFE, 0.8), 0.0)
	assert_eq(Afterimages.alpha_at(LIFE * 2.0, LIFE, 0.8), 0.0)
