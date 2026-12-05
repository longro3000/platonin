# ABOUTME: Integration tests for the bending bamboo: its leafy top holds Hopmaru up, dips under him, then flings him
# ABOUTME: high into the air whether or not jump is held; stepping off before the fling springs it back with none.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const BambooScene := preload("res://scenes/bending_bamboo.tscn")
const FLOOR_Y := 400.0

var player: Player
var bamboo: BendingBamboo


func before_each() -> void:
	var ground: Platform = PlatformScene.instantiate()
	ground.size = Vector2(1200, 40)
	ground.position = Vector2(0, FLOOR_Y + 20.0)
	add_child_autofree(ground)
	bamboo = BambooScene.instantiate()
	bamboo.position = Vector2(0, FLOOR_Y)
	bamboo.height = 120.0
	add_child_autofree(bamboo)


func after_each() -> void:
	for action in ["move_left", "move_right", "jump"]:
		Input.action_release(action)


func _drop_player_on_top() -> void:
	player = PlayerScene.instantiate()
	player.position = Vector2(0, bamboo.top_y() - 40.0)
	add_child_autofree(player)


## Waits (up to max_frames) for the first fling; while waiting, returns the lowest his feet sank on the top.
func _wait_for_fling(max_frames: int = 120) -> float:
	var lowest := -INF
	for i in max_frames:
		if get_signal_emit_count(bamboo, "flung") > 0:
			break
		await wait_physics_frames(1)
		if player.is_on_floor():
			lowest = maxf(lowest, _top_of_feet())
	return lowest


## The highest his feet rise before he starts falling again (looked at for up to max_frames).
func _peak(max_frames: int = 120) -> float:
	var highest := _top_of_feet()
	for i in max_frames:
		await wait_physics_frames(1)
		highest = minf(highest, _top_of_feet())
		if player.velocity.y > 0.0:
			break
	return highest


func _top_of_feet() -> float:
	return player.global_position.y + 16.0


func test_the_top_holds_him_up_at_its_height() -> void:
	_drop_player_on_top()
	await wait_physics_frames(12)
	assert_true(player.is_on_floor())
	assert_almost_eq(_top_of_feet(), FLOOR_Y - 120.0, 8.0, "standing on the leafy top")


func test_it_dips_under_him_then_flings_him_high() -> void:
	_drop_player_on_top()
	watch_signals(bamboo)
	var lowest := await _wait_for_fling()
	var highest := await _peak()
	assert_signal_emit_count(bamboo, "flung", 1)
	assert_gt(lowest, FLOOR_Y - 120.0 + bamboo.bend_depth - 6.0, "sank with the bend")
	var rise := (FLOOR_Y - 120.0) - highest
	assert_almost_eq(rise, bamboo.fling_height, 20.0, "flung about fling_height above the top")


func test_holding_jump_does_not_change_the_fling() -> void:
	Input.action_press("jump")  # held from long before landing, so it never counts as a jump press
	_drop_player_on_top()
	watch_signals(bamboo)
	await _wait_for_fling()
	assert_signal_emit_count(bamboo, "flung", 1)
	var highest := await _peak()
	assert_almost_eq((FLOOR_Y - 120.0) - highest, bamboo.fling_height, 20.0)


func test_walking_off_before_the_fling_springs_it_back_with_none() -> void:
	_drop_player_on_top()
	watch_signals(bamboo)
	await wait_physics_frames(20)
	assert_true(player.is_on_floor(), "landed on the top and bending")
	Input.action_press("move_right")
	await wait_seconds(1.0)
	Input.action_release("move_right")
	await wait_seconds(0.5)
	assert_signal_emit_count(bamboo, "flung", 0)
	assert_almost_eq(bamboo.top_y(), FLOOR_Y - 120.0, 0.5, "straight again")
