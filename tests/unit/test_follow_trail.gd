# ABOUTME: Unit tests for FollowTrail, which replays Hopmaru's recorded position, facing and pose half a second late
# ABOUTME: for Kasumi, stops a short way behind him when he stands still, and blinks her to him after a teleport.
extends GutTest

const STEP := 1.0 / 60.0
const GAP := 20.0

var trail: FollowTrail


func before_each() -> void:
	trail = FollowTrail.new(0.5, GAP, 48.0)


## Records count samples walking from start by step each frame; returns the positions recorded.
func _walk(start: Vector2, step: Vector2, count: int, facing_left: bool = false, pose: StringName = &"run") -> Array[Vector2]:
	var points: Array[Vector2] = []
	for i in count:
		var point := start + step * i
		assert_false(trail.record(point, facing_left, pose, STEP), "a walking step is no teleport")
		points.append(point)
	return points


func test_starts_at_him_with_no_history() -> void:
	assert_false(trail.record(Vector2(100, 50), false, &"idle", STEP), "her first sample is no teleport")
	assert_eq(trail.position(), Vector2(100 - GAP, 50), "just behind him as he faces right")
	assert_false(trail.facing_left())
	assert_eq(trail.pose(), &"idle")

	var facing_left := FollowTrail.new(0.5, GAP, 48.0)
	facing_left.record(Vector2(100, 50), true, &"fall", STEP)
	assert_eq(facing_left.position(), Vector2(100 + GAP, 50), "just behind him as he faces left")
	assert_true(facing_left.facing_left())
	assert_eq(facing_left.pose(), &"fall")


func test_replays_his_path_half_a_second_late() -> void:
	var points := _walk(Vector2(0, 100), Vector2(2, 0), 60)
	assert_almost_eq(trail.position().x, points[59 - 30].x, 0.01)
	assert_almost_eq(trail.position().y, 100.0, 0.01)
	# A climbing path replays just the same.
	var more := _walk(points[59] + Vector2(2, -3), Vector2(2, -3), 40)
	assert_almost_eq(trail.position().x, more[39 - 30].x, 0.01, "30 frames back on the climb")
	assert_almost_eq(trail.position().y, more[39 - 30].y, 0.01)


func test_stops_short_of_him_when_he_stands_still() -> void:
	var points := _walk(Vector2(0, 100), Vector2(2, 0), 60)
	var stop := points[59]
	for i in 60:
		trail.record(stop, false, &"idle", STEP)
		assert_true(trail.position().distance_to(stop) >= GAP - 0.01, "never closer than the gap (frame %d)" % i)
	assert_almost_eq(trail.position().x, stop.x - GAP, 0.01, "settled on the side she came from")
	assert_almost_eq(trail.position().y, stop.y, 0.01)
	assert_eq(trail.pose(), &"idle")


func test_stops_on_his_right_when_she_came_from_the_right() -> void:
	var points := _walk(Vector2(500, 100), Vector2(-2, 0), 60, true)
	var stop := points[59]
	for i in 60:
		trail.record(stop, true, &"idle", STEP)
		assert_true(trail.position().distance_to(stop) >= GAP - 0.01, "never closer than the gap (frame %d)" % i)
	assert_almost_eq(trail.position().x, stop.x + GAP, 0.01)


func test_she_waits_behind_him_and_hops_the_same_way_while_he_jumps_in_place() -> void:
	var points := _walk(Vector2(0, 100), Vector2(2, 0), 60)
	var stop := points[59]
	# His heights frame by frame: standing, a jump straight up that lands where he stood, standing again.
	var heights: Array[float] = []
	for i in 60:
		heights.append(stop.y)
	for i in 40:
		heights.append(stop.y - 4.0 * i * (39 - i) / 39.0)
	for i in 60:
		heights.append(stop.y)
	for k in heights.size():
		var pose := &"jump" if heights[k] < stop.y else &"idle"
		trail.record(Vector2(stop.x, heights[k]), false, pose, STEP)
		if k >= 60:
			assert_almost_eq(trail.position().x, stop.x - GAP, 0.01, "she stays behind him (frame %d)" % k)
			assert_almost_eq(trail.position().y, heights[k - 30], 0.01, "his height half a second ago (frame %d)" % k)
	assert_almost_eq(trail.position(), Vector2(stop.x - GAP, stop.y), Vector2(0.01, 0.01), "back on the ground")


func test_she_stands_idle_while_she_waits_for_him() -> void:
	# He runs, slows to a stop and stands. Half a second later she still replays his slowing run, but she already
	# waits at the gap, so she stands rather than running on the spot.
	var points := _walk(Vector2(0, 100), Vector2(2, 0), 60)
	var slowing := _walk(points[59] + Vector2(0.5, 0), Vector2(0.5, 0), 12)
	var stop := slowing[11]
	for i in 20:
		trail.record(stop, false, &"idle", STEP)
	assert_almost_eq(trail.position().x, stop.x - GAP, 0.01, "waiting at the gap")
	assert_eq(trail.pose(), &"idle")


func test_keeps_pose_and_facing_from_the_same_moment() -> void:
	_walk(Vector2(0, 100), Vector2(3, 0), 40, false, &"run")
	# From the next sample on he is knocked up and on while facing left: those samples carry the new facing and pose.
	var turn := Vector2(120, 99)
	for i in 40:
		trail.record(turn + Vector2(3 * i, -1 * i), true, &"jump", STEP)
		if i < 30:
			assert_false(trail.facing_left(), "still the facing from half a second ago (frame %d)" % i)
			assert_eq(trail.pose(), &"run", "still the pose from half a second ago (frame %d)" % i)
	assert_true(trail.facing_left())
	assert_eq(trail.pose(), &"jump")


func test_a_teleport_blinks_her_to_him() -> void:
	var points := _walk(Vector2(0, 100), Vector2(2, 0), 60)
	var spot := points[59] + Vector2(200, -40)
	assert_true(trail.record(spot, false, &"fall", STEP), "a 200px jump in one sample is a teleport")
	assert_eq(trail.position(), spot - Vector2(GAP, 0), "just behind the new spot")
	# Walking on from the new spot, she never goes back over the old path.
	for i in 60:
		assert_false(trail.record(spot + Vector2(2 * i, 0), false, &"run", STEP))
		assert_true(trail.position().x >= spot.x - GAP - 0.01, "never back on the old path (frame %d)" % i)


func test_a_teleport_facing_left_puts_her_on_his_right() -> void:
	_walk(Vector2(0, 100), Vector2(2, 0), 20)
	assert_true(trail.record(Vector2(-300, 100), true, &"idle", STEP))
	assert_eq(trail.position(), Vector2(-300 + GAP, 100))


func test_a_short_hop_is_no_teleport() -> void:
	_walk(Vector2(0, 100), Vector2(2, 0), 20)
	assert_false(trail.record(Vector2(38 + 40, 100), false, &"run", STEP), "40px is within the blink distance")
