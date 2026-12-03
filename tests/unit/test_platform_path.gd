# ABOUTME: Unit tests for PlatformPath, the back-and-forth route of a moving platform.
# ABOUTME: Covers the pause at each end, linear travel, the return trip, looping, and static platforms.
extends GutTest

const TRAVEL := Vector2(140, 0)
const SPEED := 70.0  # 2s each way
const PAUSE := 0.5

var path: PlatformPath


func before_each() -> void:
	path = PlatformPath.new(TRAVEL, SPEED, PAUSE)


func test_waits_at_the_start_first() -> void:
	assert_eq(path.offset_at(0.0), Vector2.ZERO)
	assert_eq(path.offset_at(PAUSE - 0.01), Vector2.ZERO)


func test_travels_linearly_toward_the_far_end() -> void:
	assert_almost_eq(path.offset_at(PAUSE + 1.0), Vector2(70, 0), Vector2(0.01, 0.01))


func test_waits_at_the_far_end() -> void:
	assert_almost_eq(path.offset_at(PAUSE + 2.0), TRAVEL, Vector2(0.01, 0.01))
	assert_almost_eq(path.offset_at(PAUSE + 2.0 + PAUSE - 0.01), TRAVEL, Vector2(0.01, 0.01))


func test_comes_back_the_same_way() -> void:
	assert_almost_eq(path.offset_at(PAUSE * 2.0 + 2.0 + 1.0), Vector2(70, 0), Vector2(0.01, 0.01))


func test_loops_forever() -> void:
	var cycle := path.cycle_time()
	assert_almost_eq(cycle, 2.0 * (2.0 + PAUSE), 0.0001)
	assert_almost_eq(path.offset_at(cycle * 3.0 + PAUSE + 1.0), Vector2(70, 0), Vector2(0.01, 0.01))


func test_works_vertically() -> void:
	var lift := PlatformPath.new(Vector2(0, -100), 100.0, 0.0)
	assert_almost_eq(lift.offset_at(0.5), Vector2(0, -50), Vector2(0.01, 0.01))


func test_no_travel_means_static() -> void:
	var still := PlatformPath.new(Vector2.ZERO, SPEED, PAUSE)
	assert_eq(still.offset_at(3.0), Vector2.ZERO)
	assert_false(still.moves())
	assert_true(path.moves())


func test_no_speed_means_static() -> void:
	var stuck := PlatformPath.new(TRAVEL, 0.0, PAUSE)
	assert_eq(stuck.offset_at(3.0), Vector2.ZERO)
	assert_false(stuck.moves())
