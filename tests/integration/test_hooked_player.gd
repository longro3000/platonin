# ABOUTME: Integration tests for Hopmaru held by a boss's hook (Kagari's hook charge): he can't walk, jump or fall, but
# ABOUTME: a dash still goes, and once the hook lets go he moves freely again.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const STAND_Y := 164.0
const ACTIONS := ["move_left", "move_right", "jump", "dash"]

var player: Player


func before_each() -> void:
	var platform: Platform = PlatformScene.instantiate()
	platform.size = Vector2(2000, 40)
	platform.position = Vector2(0, 200)
	add_child_autofree(platform)
	player = PlayerScene.instantiate()
	player.position = Vector2(0, STAND_Y)
	add_child_autofree(player)
	await wait_physics_frames(4)


func after_each() -> void:
	for action in ACTIONS:
		Input.action_release(action)


func _send(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(action: StringName) -> void:
	_send(action, true)
	await wait_physics_frames(1)
	_send(action, false)


func test_held_he_cannot_walk_or_jump() -> void:
	player.held_by_hook = true
	_send(&"move_right", true)
	await _tap(&"jump")
	await wait_physics_frames(20)
	assert_almost_eq(player.global_position.x, 0.0, 0.5)
	assert_almost_eq(player.global_position.y, STAND_Y, 0.5)


func test_held_in_the_air_he_hangs_where_the_hook_caught_him() -> void:
	player.global_position = Vector2(0, 0)
	player.velocity = Vector2.ZERO
	player.held_by_hook = true
	await wait_physics_frames(20)
	assert_almost_eq(player.global_position.y, 0.0, 0.5)


func test_held_he_can_still_dash_and_stops_once_the_dash_ends() -> void:
	player.held_by_hook = true
	await _tap(&"dash")
	await wait_physics_frames(2)
	assert_true(player.is_dashing())
	await wait_seconds(player.tuning.dash_time + 0.1)
	var x := player.global_position.x
	assert_gt(x, 40.0, "the dash carried him")
	await wait_physics_frames(10)
	assert_almost_eq(player.global_position.x, x, 0.5, "then the hook holds him again")


func test_let_go_he_walks_again() -> void:
	player.held_by_hook = true
	await wait_physics_frames(5)
	player.held_by_hook = false
	_send(&"move_right", true)
	await wait_physics_frames(20)
	assert_gt(player.global_position.x, 20.0)
