# ABOUTME: Integration tests for moving platforms: a Platform with a travel offset moves back and forth with real physics,
# ABOUTME: carries the player riding it, and counts as the platform he stands on; a Platform without travel stays put.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")

var player: Player


func after_each() -> void:
	for action in ["move_left", "move_right", "jump"]:
		Input.action_release(action)


func _platform(at: Vector2, travel: Vector2 = Vector2.ZERO, speed: float = 100.0, pause: float = 0.2) -> Platform:
	var platform: Platform = PlatformScene.instantiate()
	platform.size = Vector2(160, 32)
	platform.position = at
	platform.travel = travel
	platform.travel_speed = speed
	platform.end_pause = pause
	add_child_autofree(platform)
	return platform


func _spawn_player(at: Vector2) -> void:
	player = PlayerScene.instantiate()
	player.position = at
	add_child_autofree(player)


func test_platform_without_travel_stays_put() -> void:
	var platform := _platform(Vector2(0, 200))
	await wait_seconds(1.0)
	assert_eq(platform.position, Vector2(0, 200))


func test_moving_platform_reaches_the_far_end_and_comes_back() -> void:
	var platform := _platform(Vector2(0, 200), Vector2(100, 0), 200.0, 0.2)
	var furthest := 0.0
	for i in 60:
		await wait_physics_frames(1)
		furthest = maxf(furthest, platform.position.x)
	assert_almost_eq(furthest, 100.0, 1.0, "reached the far end")
	await wait_seconds(0.8)
	assert_lt(platform.position.x, 50.0, "on its way back")
	assert_eq(platform.position.y, 200.0, "never drifts off its line")


func test_collision_moves_with_the_platform() -> void:
	var platform := _platform(Vector2(0, 200), Vector2(100, 0), 200.0, 0.2)
	await wait_seconds(0.6)
	var physics_x := PhysicsServer2D.body_get_direct_state(platform.get_rid()).transform.origin.x
	assert_almost_eq(physics_x, platform.position.x, 4.0)


func test_player_rides_a_sideways_platform() -> void:
	var platform := _platform(Vector2(0, 200), Vector2(120, 0), 60.0, 1.0)
	_spawn_player(Vector2(0, 168))
	await wait_physics_frames(20)
	assert_true(player.is_on_floor())
	assert_eq(player.standing_on(), platform)
	var offset := player.position.x - platform.position.x
	await wait_seconds(2.0)
	assert_gt(platform.position.x, 60.0, "platform moved")
	assert_almost_eq(player.position.x - platform.position.x, offset, 3.0, "player moved with it")
	assert_true(player.is_on_floor())


func test_player_rides_a_lift_up() -> void:
	var lift := _platform(Vector2(0, 200), Vector2(0, -120), 80.0, 0.2)
	_spawn_player(Vector2(0, 168))
	await wait_physics_frames(20)
	await wait_seconds(1.6)
	assert_lt(lift.position.y, 120.0, "lift went up")
	assert_almost_eq(player.position.y, lift.position.y - 32.0, 3.0, "player stands on top of it")


func test_a_moving_platform_settles_on_its_target_position_each_frame() -> void:
	var platform := _platform(Vector2(0, 200), Vector2(300, 0), 120.0, 0.0)
	for i in 10:
		await wait_physics_frames(1)
		assert_almost_eq(platform.global_position, platform.target_position(), Vector2(0.01, 0.01))
	assert_gt(platform.global_position.x, 0.0, "it is moving")


func test_target_position_of_a_still_platform_is_where_it_stands() -> void:
	var platform := _platform(Vector2(40, 200))
	await wait_physics_frames(2)
	assert_eq(platform.target_position(), platform.global_position)


func test_a_speed_scale_runs_the_route_that_many_times_faster() -> void:
	var calm := _platform(Vector2(0, 200), Vector2(400, 0), 100.0, 0.0)
	var quick := _platform(Vector2(0, 400), Vector2(400, 0), 100.0, 0.0)
	quick.speed_scale = 1.5
	await wait_seconds(1.0)
	assert_almost_eq(quick.global_position.x, calm.global_position.x * 1.5, 4.0)
