# ABOUTME: Integration tests for the Player scene running real physics on a real platform.
# ABOUTME: Drives the player through the project's input actions frame by frame.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")

var player: Player
var floor_platform: Platform


func before_each() -> void:
	floor_platform = PlatformScene.instantiate()
	floor_platform.size = Vector2(4000, 40)
	floor_platform.position = Vector2(0, 200)
	add_child_autofree(floor_platform)

	player = PlayerScene.instantiate()
	player.position = Vector2(0, 100)
	add_child_autofree(player)


func after_each() -> void:
	for action in ["move_left", "move_right", "jump"]:
		Input.action_release(action)


func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _release(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = false
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func test_falls_and_lands_on_platform() -> void:
	await wait_physics_frames(60)
	assert_true(player.is_on_floor(), "player should rest on the floor")
	assert_lt(player.position.y, floor_platform.position.y, "player should be above the floor")


func test_holding_right_moves_right() -> void:
	await wait_physics_frames(30)
	var start_x := player.position.x
	_press("move_right")
	await wait_physics_frames(30)
	assert_gt(player.position.x, start_x + 50.0)


func test_jump_leaves_the_floor_and_lands_again() -> void:
	await wait_physics_frames(60)
	var floor_y := player.position.y
	_press("jump")
	await wait_physics_frames(10)
	assert_false(player.is_on_floor(), "player should be airborne after jumping")
	assert_lt(player.position.y, floor_y - 40.0, "player should rise noticeably")
	_release("jump")
	await wait_physics_frames(90)
	assert_true(player.is_on_floor(), "player should land again")
	assert_almost_eq(player.position.y, floor_y, 1.0)


func test_short_tap_jumps_lower_than_held_jump() -> void:
	await wait_physics_frames(60)
	var floor_y := player.position.y

	_press("jump")
	var held_peak := floor_y
	for i in 40:
		await wait_physics_frames(1)
		held_peak = minf(held_peak, player.position.y)
	_release("jump")
	await wait_physics_frames(60)

	_press("jump")
	await wait_physics_frames(3)
	_release("jump")
	var tap_peak := floor_y
	for i in 40:
		await wait_physics_frames(1)
		tap_peak = minf(tap_peak, player.position.y)

	assert_lt(held_peak, tap_peak, "holding jump should reach higher than a tap")


func test_respawn_at_resets_position_and_velocity() -> void:
	player.velocity = Vector2(123, 456)
	player.respawn_at(Vector2(10, 20))
	assert_eq(player.global_position, Vector2(10, 20))
	assert_eq(player.velocity, Vector2.ZERO)


func test_with_controls_off_he_ignores_moves_and_jumps_but_still_falls() -> void:
	player.controls_enabled = false
	await wait_physics_frames(60)
	assert_true(player.is_on_floor(), "gravity still works")
	var start := player.position
	_press("move_right")
	_press("jump")
	await wait_physics_frames(20)
	assert_almost_eq(player.position.x, start.x, 0.5)
	assert_almost_eq(player.position.y, start.y, 0.5)
	player.controls_enabled = true
	await wait_physics_frames(20)
	assert_gt(player.position.x, start.x + 20.0, "moves again once controls are back")


func test_knock_back_pushes_him_the_given_way_without_hurting() -> void:
	await wait_physics_frames(60)
	var hp := player.health.hp
	player.knock_back(-1.0)
	await wait_physics_frames(10)
	assert_lt(player.position.x, -10.0)
	assert_eq(player.health.hp, hp)
