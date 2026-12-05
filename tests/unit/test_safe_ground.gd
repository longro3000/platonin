# ABOUTME: Unit tests for SafeGround, where Hopmaru comes back after a fall: the last spot he stood on still, solid
# ABOUTME: ground, away from hazards, while not invulnerable, pulled in from the floor's edges.
extends GutTest

const SPAWN := Vector2(100, 560)
## A 400px-wide floor whose top is at y 576 (a standing player's center sits 16px above it).
const FLOOR := Rect2(0, 576, 400, 40)

var safe: SafeGround


func before_each() -> void:
	safe = SafeGround.new(SPAWN)


func test_starts_at_the_spawn_point() -> void:
	assert_eq(safe.position(), SPAWN)


func test_remembers_where_he_stood_on_still_ground() -> void:
	safe.observe(Vector2(200, 560), FLOOR, [], false)
	assert_eq(safe.position(), Vector2(200, 560))


func test_ignores_moments_off_still_ground() -> void:
	safe.observe(Vector2(200, 560), FLOOR, [], false)
	safe.observe(Vector2(260, 500), Rect2(), [], false)
	assert_eq(safe.position(), Vector2(200, 560), "an empty floor rect means airborne or on moving / crumbling ground")


func test_ignores_spots_inside_or_near_a_danger_zone() -> void:
	safe.observe(Vector2(120, 560), FLOOR, [], false)
	var spikes := Rect2(200, 566, 64, 10)
	safe.observe(Vector2(230, 560), FLOOR, [spikes], false)
	safe.observe(Vector2(200 - SafeGround.HAZARD_MARGIN + 4, 560), FLOOR, [spikes], false)
	assert_eq(safe.position(), Vector2(120, 560))
	safe.observe(Vector2(200 - SafeGround.HAZARD_MARGIN - 4, 560), FLOOR, [spikes], false)
	assert_eq(safe.position(), Vector2(200 - SafeGround.HAZARD_MARGIN - 4, 560))


func test_ignores_spots_where_he_was_just_hurt() -> void:
	safe.observe(Vector2(120, 560), FLOOR, [], false)
	safe.observe(Vector2(180, 560), FLOOR, [], true)
	assert_eq(safe.position(), Vector2(120, 560))


func test_pulls_a_spot_at_the_edge_back_onto_the_floor() -> void:
	safe.observe(Vector2(FLOOR.end.x + 10, 560), FLOOR, [], false)
	assert_eq(safe.position(), Vector2(FLOOR.end.x - SafeGround.EDGE_INSET, 560))
	safe.observe(Vector2(-12, 560), FLOOR, [], false)
	assert_eq(safe.position(), Vector2(SafeGround.EDGE_INSET, 560))


func test_a_floor_narrower_than_the_insets_keeps_its_middle() -> void:
	safe.observe(Vector2(10, 560), Rect2(0, 576, 30, 40), [], false)
	assert_eq(safe.position(), Vector2(15, 560))


func test_ignores_a_spot_that_is_not_on_top_of_the_floor() -> void:
	safe.observe(Vector2(200, 560), FLOOR, [], false)
	safe.observe(Vector2(200, FLOOR.end.y + 300), FLOOR, [], false)
	assert_eq(safe.position(), Vector2(200, 560), "a stale floor from before a fall must not count")
