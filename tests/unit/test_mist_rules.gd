# ABOUTME: Unit tests for MistRules: a point is in the mist inside one of its rects, clear inside a hole's circle, and
# ABOUTME: hidden only in the mist and out of every hole; the clear radii and where a hidden foe's eyes show.
extends GutTest

const RECTS := [Rect2(0, 0, 200, 100), Rect2(400, 0, 100, 100)]


func test_a_point_in_a_rect_is_in_mist() -> void:
	assert_true(MistRules.in_mist(Vector2(50, 50), RECTS))
	assert_true(MistRules.in_mist(Vector2(450, 10), RECTS), "any of its rects")
	assert_true(MistRules.in_mist(Vector2(0, 0), RECTS), "a rect's corner is in it")
	assert_false(MistRules.in_mist(Vector2(300, 50), RECTS), "between the rects")
	assert_false(MistRules.in_mist(Vector2(50, 150), RECTS), "below them")
	assert_false(MistRules.in_mist(Vector2(50, 50), []), "no rects, no mist")


func test_a_point_inside_a_hole_is_clear() -> void:
	var holes := [Vector3(100, 50, 96), Vector3(450, 50, 256)]
	assert_true(MistRules.is_clear(Vector2(100, 50), holes), "a hole's middle")
	assert_true(MistRules.is_clear(Vector2(190, 50), holes), "90px out of a 96px hole")
	assert_false(MistRules.is_clear(Vector2(0, 50), holes), "100px out of a 96px hole")
	assert_true(MistRules.is_clear(Vector2(450, 300), holes), "250px out of a 256px hole")
	assert_false(MistRules.is_clear(Vector2(100, 50), []), "no holes, nothing clear")


func test_hidden_needs_mist_and_no_hole() -> void:
	var holes := [Vector3(20, 50, 96)]
	assert_true(MistRules.hidden(Vector2(180, 50), RECTS, holes), "in the mist, past the hole")
	assert_false(MistRules.hidden(Vector2(60, 50), RECTS, holes), "in the mist, inside the hole")
	assert_false(MistRules.hidden(Vector2(300, 50), RECTS, holes), "out of the mist")
	assert_true(MistRules.hidden(Vector2(450, 50), RECTS, []), "in the mist with no holes at all")


func test_the_clear_radii_match_the_spec() -> void:
	assert_eq(MistRules.PLAYER_CLEAR, 96.0)
	assert_eq(MistRules.LANTERN_CLEAR, 256.0)


func test_a_hidden_foe_s_eyes_sit_at_its_head_toward_its_facing() -> void:
	var head := Vector2(300, 200)
	var right := MistRules.eye_spot(head, 1.0)
	var left := MistRules.eye_spot(head, -1.0)
	assert_gt(right.x, head.x, "facing right, its eyes sit right of its head's middle")
	assert_lt(left.x, head.x, "facing left, they sit left of it")
	assert_eq(right.y, left.y, "at the same height either way")
	assert_gt(right.y, head.y, "a little below the top of its head")
	assert_lt(right.y - head.y, 16.0, "in its upper half")


func test_a_hole_is_wholly_clear_out_to_its_radius() -> void:
	for edge in [0.6 * 32.0, 32.0, 1.4 * 32.0]:
		for radius in [MistRules.PLAYER_CLEAR, MistRules.LANTERN_CLEAR]:
			assert_eq(MistRules.hole_cover(0.0, radius, edge), 0.0, "clear at the middle")
			assert_eq(MistRules.hole_cover(radius - 1.0, radius, edge), 0.0, "clear just inside the radius")
			assert_eq(MistRules.hole_cover(radius, radius, edge), 0.0, "clear at the radius itself")


func test_a_hole_s_edge_fades_back_to_mist_past_its_radius() -> void:
	var edge := 32.0
	var radius := MistRules.PLAYER_CLEAR
	var halfway := MistRules.hole_cover(radius + edge / 2.0, radius, edge)
	assert_gt(halfway, 0.0, "half mist halfway through the feather")
	assert_lt(halfway, 1.0, "but not whole mist yet")
	assert_eq(MistRules.hole_cover(radius + edge, radius, edge), 1.0, "whole mist at the feather's far side")
	assert_eq(MistRules.hole_cover(radius + edge + 50.0, radius, edge), 1.0, "and beyond it")


func test_the_mist_covers_its_rects_wholly_and_fades_past_them() -> void:
	var edge := 32.0
	var holes := [Vector3(20, 50, 96)]
	assert_eq(MistRules.cover(Vector2(180, 50), RECTS, holes, edge), 1.0, "whole inside a rect, past the hole")
	assert_eq(MistRules.cover(Vector2(110, 50), RECTS, holes, edge), 0.0, "none inside the hole")
	var past_edge := MistRules.cover(Vector2(216, 50), RECTS, holes, edge)
	assert_gt(past_edge, 0.0, "the mist fades out just past a rect's edge")
	assert_lt(past_edge, 1.0, "softly")
	assert_eq(MistRules.cover(Vector2(300, 50), RECTS, holes, edge), 0.0, "and is gone a feather past it")
