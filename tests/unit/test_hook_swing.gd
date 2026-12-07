# ABOUTME: Unit tests for HookSwing, Hopmaru's pendulum on a hook ring: he stays a rope's length from the ring, swings
# ABOUTME: through the bottom and up the other side, pumps higher with left / right, and lets go with the swing's speed.
extends GutTest

const ANCHOR := Vector2(500, 200)
const GRAVITY := 2000.0
const PUMP := 600.0
const DT := 1.0 / 60.0


func _swing_from(offset: Vector2, velocity: Vector2 = Vector2.ZERO) -> HookSwing:
	return HookSwing.new(ANCHOR, ANCHOR + offset, velocity)


func test_he_hangs_a_rope_s_length_from_the_ring() -> void:
	var swing := _swing_from(Vector2(-120, 160))
	assert_almost_eq(swing.length, 200.0, 0.01)
	for i in 90:
		swing.step(DT, 0.0, GRAVITY, PUMP)
		assert_almost_eq(swing.position().distance_to(ANCHOR), 200.0, 0.01)


func test_let_go_from_one_side_he_swings_through_the_bottom_to_the_other() -> void:
	var swing := _swing_from(Vector2(-200, 0).rotated(deg_to_rad(-45)))
	var start := swing.position()
	var lowest := start.y
	var furthest := start.x
	for i in 120:
		swing.step(DT, 0.0, GRAVITY, PUMP)
		lowest = maxf(lowest, swing.position().y)
		furthest = maxf(furthest, swing.position().x)
	assert_almost_eq(lowest, ANCHOR.y + 200.0, 1.0, "through the bottom")
	assert_almost_eq(furthest - ANCHOR.x, ANCHOR.x - start.x, 6.0, "and as high up the other side")


func test_at_the_bottom_he_moves_as_fast_as_the_drop_allows() -> void:
	var swing := _swing_from(Vector2(-200, 0))
	var fastest := 0.0
	for i in 60:
		swing.step(DT, 0.0, GRAVITY, PUMP)
		fastest = maxf(fastest, swing.velocity().length())
	assert_almost_eq(fastest, sqrt(2.0 * GRAVITY * 200.0), 15.0)


func test_his_speed_always_runs_across_the_rope() -> void:
	var swing := _swing_from(Vector2(-150, 100))
	for i in 20:
		swing.step(DT, 0.0, GRAVITY, PUMP)
	var rope := (swing.position() - ANCHOR).normalized()
	assert_almost_eq(swing.velocity().normalized().dot(rope), 0.0, 0.001)


func test_catching_the_ring_on_the_run_keeps_his_speed_across_the_rope() -> void:
	var swing := _swing_from(Vector2(0, 200), Vector2(400, 0))
	assert_almost_eq(swing.velocity(), Vector2(400, 0), Vector2(0.01, 0.01))


func test_reeling_in_shortens_the_rope_at_the_reel_s_speed_and_no_further() -> void:
	var swing := _swing_from(Vector2(0, 200))
	swing.reel(0.1, 120.0, 500.0)
	assert_almost_eq(swing.length, 150.0, 0.01)
	swing.reel(1.0, 120.0, 500.0)
	assert_almost_eq(swing.length, 120.0, 0.01)
	assert_almost_eq(swing.position().distance_to(ANCHOR), 120.0, 0.01)


func test_pumping_swings_him_higher() -> void:
	var still := _swing_from(Vector2(-60, 190))
	var pumped := _swing_from(Vector2(-60, 190))
	var high_still := INF
	var high_pumped := INF
	for i in 240:
		still.step(DT, 0.0, GRAVITY, PUMP)
		var dir := signf(pumped.velocity().x)
		pumped.step(DT, dir, GRAVITY, PUMP)
		high_still = minf(high_still, still.position().y)
		high_pumped = minf(high_pumped, pumped.position().y)
	assert_lt(high_pumped, high_still - 20.0)
