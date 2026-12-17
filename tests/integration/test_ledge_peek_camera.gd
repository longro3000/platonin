# ABOUTME: Integration tests for the level camera's ledge peek: once he stands still it looks down past a ledge he faces
# ABOUTME: or up at a walkway ahead, never at a wall he hugs, a tunnel ceiling over him, or right as he stops; still shakes.
# A one-way ledge over his head is a walkway he can jump up through, so the camera still peeks up at it.
# Where the camera's limits already hold the view off him, a peek never takes the view further than its most.
extends GutTest

## Long enough to stand still past the dwell and for the peek to ease almost all the way to its target.
const SETTLE := 2.5
const PRISON_TUNNEL := "res://tests/fixtures/prison_tunnel.tscn"

var level: Level


func after_each() -> void:
	if is_instance_valid(level):
		level.free()


## Opens a level without its foes and hazards (they would knock Hopmaru about), with him standing at x on a floor
## whose top is at floor_top.
func _stand_in(path: String, x: float, floor_top: float, settle: float = SETTLE) -> ShakeCamera:
	level = load(path).instantiate()
	add_child(level)
	for node in level.get_children():
		if node is Enemy or node is SwingingLog or node is Spikes:
			node.free()
	level.player.global_position = Vector2(x, floor_top - 16.0)
	await wait_seconds(settle)
	return level.player.get_node("Camera2D")


func test_at_a_street_s_end_over_the_cellar_it_looks_down() -> void:
	# 2-1: StreetB ends at x 2150, 320px over CellarA.
	var camera := await _stand_in("res://scenes/levels/level_2_1.tscn", 2110.0, 760.0)
	assert_true(level.player.is_on_floor())
	assert_gt(camera.peek_offset, 100.0)
	assert_almost_eq(camera.offset.y, camera.peek_offset, 0.01)


func test_hugging_a_wall_it_stays_on_hopmaru() -> void:
	# 2-3: StreetB (top 760) runs into the Keep's wall at x 1612; Hopmaru is 28px wide.
	var camera := await _stand_in("res://scenes/levels/level_2_3.tscn", 1597.0, 760.0)
	assert_true(level.player.is_on_floor())
	assert_almost_eq(camera.peek_offset, 0.0, 1.0)


func test_right_after_he_stops_it_waits_before_peeking() -> void:
	var camera := await _stand_in("res://scenes/levels/level_2_1.tscn", 2110.0, 760.0, 0.3)
	assert_almost_eq(camera.peek_offset, 0.0, 0.01)


func test_on_open_floor_it_stays_on_hopmaru() -> void:
	var camera := await _stand_in("res://scenes/levels/level_2_1.tscn", 500.0, 760.0)
	assert_almost_eq(camera.peek_offset, 0.0, 1.0)


func test_before_a_walkway_overhead_it_looks_up() -> void:
	# 3-1: CanopyLog (top 480) spans x 950..1250 over FloorA (760).
	var camera := await _stand_in("res://scenes/levels/level_3_1.tscn", 850.0, 760.0)
	assert_lt(camera.peek_offset, -60.0)


func test_under_a_thick_tunnel_ceiling_it_stays_on_hopmaru() -> void:
	# Prison tunnel: CeilingA (x -100..300) is rock 240px thick, its underside 240px over the floor (top 700).
	var camera := await _stand_in(PRISON_TUNNEL, 120.0, 700.0)
	assert_true(level.player.is_on_floor())
	assert_almost_eq(camera.peek_offset, 0.0, 1.0)


func test_where_the_tunnel_ceiling_changes_pieces_it_stays_on_hopmaru() -> void:
	# Straight up is CeilingA, ahead is CeilingB (x 300..600): one ceiling in two pieces, level underneath.
	var camera := await _stand_in(PRISON_TUNNEL, 240.0, 700.0)
	assert_true(level.player.is_on_floor())
	assert_almost_eq(camera.peek_offset, 0.0, 1.0)


func test_at_a_tunnel_mouth_it_still_looks_up_at_a_ledge_ahead() -> void:
	# The tunnel opens at x 600 into a tall chamber; the Ledge (top 370, x 660..900) lies ahead of x 560.
	var camera := await _stand_in(PRISON_TUNNEL, 560.0, 700.0)
	assert_true(level.player.is_on_floor())
	assert_lt(camera.peek_offset, -60.0)


func test_under_a_one_way_ledge_it_still_looks_up_at_it() -> void:
	# The chamber's OneWayLedge (top 400, x 980..1220) hangs 300px over the floor: Hopmaru can jump up through it, so it
	# is a ledge to reach, not a ceiling over him.
	var camera := await _stand_in(PRISON_TUNNEL, 1060.0, 700.0)
	assert_true(level.player.is_on_floor())
	assert_lt(camera.peek_offset, -60.0)


func test_it_still_shakes_on_top_of_a_peek() -> void:
	var camera := await _stand_in("res://scenes/levels/level_2_1.tscn", 2110.0, 760.0)
	camera.shake(1.0)
	await wait_process_frames(2)
	assert_ne(camera.offset, Vector2(0.0, camera.peek_offset), "the shake moves the camera off the peek")
	await wait_seconds(1.0)
	assert_almost_eq(camera.offset.y, camera.peek_offset, 0.01, "and settles back onto it")


func test_at_the_maze_floor_under_a_shaft_it_keeps_hopmaru_in_view() -> void:
	# 4-5: the deep drop (x 2560..2944) lands on the maze's bottom floor (top 2048), where the camera's bottom limit
	# already holds the view well above him. Its wall rises ahead of him, but the peek never takes the view further from
	# him than its most.
	var camera := await _stand_in("res://scenes/levels/level_4_5.tscn", 2848.0, 2048.0)
	assert_true(level.player.is_on_floor())
	var from_him := camera.get_screen_center_position().y - level.player.global_position.y
	assert_gte(from_him, -LedgePeek.new().max_peek - 1.0, "the view stays within a peek of Hopmaru (%.0fpx)" % from_him)


func test_before_a_walkway_overhead_in_a_limit_held_view_it_looks_up_only_as_far_as_its_most() -> void:
	# 3-1: before CanopyLog (top 480) over FloorA (760), the camera's bottom limit already holds the view about 84px
	# above Hopmaru, so the peek up at the walkway adds only what is left of its most: about 76px of the 88px it would
	# otherwise take.
	var camera := await _stand_in("res://scenes/levels/level_3_1.tscn", 850.0, 760.0)
	assert_almost_eq(camera.peek_offset, -75.5, 2.0, "the walkway peek, trimmed to what is left")
	var from_him := camera.get_screen_center_position().y - level.player.global_position.y
	assert_almost_eq(from_him, -LedgePeek.new().max_peek, 2.0, "the view ends up its most above him")
