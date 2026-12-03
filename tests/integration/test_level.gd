# ABOUTME: Integration tests for the grey-box level: spawning, falling into pits, and reaching the goal.
# ABOUTME: Loads the real main scene and checks the rules that tie player, pits and goal together.
extends GutTest

const MainScene := preload("res://scenes/main.tscn")

var level: Level


func before_each() -> void:
	level = MainScene.instantiate()
	add_child_autofree(level)
	watch_signals(level)


func test_player_starts_at_spawn_point() -> void:
	assert_eq(level.player.global_position, level.spawn_point.global_position)


func test_falling_below_kill_line_respawns_player() -> void:
	level.player.global_position = Vector2(level.spawn_point.global_position.x, level.kill_y + 50.0)
	await wait_physics_frames(2)
	assert_almost_eq(level.player.global_position.x, level.spawn_point.global_position.x, 1.0)
	assert_lt(level.player.global_position.y, level.kill_y)
	assert_signal_emitted(level, "respawned")


func test_reaching_goal_completes_level_once() -> void:
	level.player.global_position = level.goal.global_position
	await wait_physics_frames(5)
	level.player.global_position = level.spawn_point.global_position
	await wait_physics_frames(5)
	level.player.global_position = level.goal.global_position
	await wait_physics_frames(5)
	assert_signal_emit_count(level, "completed", 1)
	assert_true(level.is_complete)


func test_completion_message_hidden_until_goal_reached() -> void:
	assert_false(level.complete_label.visible)
	level.player.global_position = level.goal.global_position
	await wait_physics_frames(5)
	assert_true(level.complete_label.visible)
