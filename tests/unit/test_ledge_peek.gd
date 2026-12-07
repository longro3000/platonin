# ABOUTME: Unit tests for LedgePeek, the camera's ledge peek rules: once Hopmaru stands still, how far to look down past a
# ABOUTME: ledge ahead or up at a platform ahead so the surface comes into view, and easing toward that peek.
extends GutTest

## Seconds stood still, well past the dwell.
const STILL := 2.0

var peek: LedgePeek


func before_each() -> void:
	peek = LedgePeek.new()
	peek.view_half_height = 240.0
	peek.margin = 48.0
	peek.max_peek = 160.0
	peek.speed = 4.0
	peek.dwell = 0.5


# --- the target ---

func test_no_peek_on_open_floor() -> void:
	assert_eq(peek.target(STILL, 0.0, 0.0), 0.0)


func test_a_deep_drop_ahead_peeks_down_until_its_floor_is_in_view() -> void:
	# A street 320px over a cellar: the cellar floor must end up margin inside the view's bottom edge.
	assert_almost_eq(peek.target(STILL, 320.0, 0.0), 320.0 - (240.0 - 48.0), 0.01)


func test_a_drop_already_in_view_needs_no_peek() -> void:
	assert_eq(peek.target(STILL, 120.0, 0.0), 0.0)


func test_a_pit_with_no_floor_below_peeks_all_the_way() -> void:
	assert_eq(peek.target(STILL, INF, 0.0), 160.0)


func test_a_very_deep_drop_is_capped() -> void:
	assert_eq(peek.target(STILL, 900.0, 0.0), 160.0)


func test_a_platform_ahead_out_of_view_above_peeks_up() -> void:
	# A walkway 280px above the floor: its top must end up margin inside the view's top edge.
	assert_almost_eq(peek.target(STILL, 0.0, 280.0), -(280.0 - (240.0 - 48.0)), 0.01)


func test_a_platform_above_already_in_view_needs_no_peek() -> void:
	assert_eq(peek.target(STILL, 0.0, 100.0), 0.0)


func test_a_ledge_below_wins_over_a_platform_above() -> void:
	assert_gt(peek.target(STILL, 320.0, 280.0), 0.0)


func test_no_peek_while_moving_or_in_the_air() -> void:
	assert_eq(peek.target(0.0, 320.0, 0.0), 0.0)
	assert_eq(peek.target(0.0, 0.0, 280.0), 0.0)


func test_no_peek_until_he_has_stood_still_a_moment() -> void:
	assert_eq(peek.target(0.49, 320.0, 0.0), 0.0, "just stopped: the camera stays put")
	assert_gt(peek.target(0.5, 320.0, 0.0), 0.0)


# --- easing ---

func test_easing_moves_part_way_toward_the_target() -> void:
	var next := peek.step(0.0, 100.0, 0.1)
	assert_almost_eq(next, 40.0, 0.01, "speed 4 for 0.1s covers 40% of the way")


func test_easing_never_overshoots() -> void:
	assert_eq(peek.step(0.0, 100.0, 1.0), 100.0)
	assert_eq(peek.step(100.0, 0.0, 5.0), 0.0)


func test_easing_back_from_a_peek_up() -> void:
	assert_almost_eq(peek.step(-80.0, 0.0, 0.1), -48.0, 0.01)
