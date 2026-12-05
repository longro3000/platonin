# ABOUTME: Integration tests for the player's animated ninja sprite.
# ABOUTME: Checks animations exist, follow movement state, and flip with direction.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")

var player: Player
var sprite: AnimatedSprite2D


func before_each() -> void:
	var floor_platform: Platform = PlatformScene.instantiate()
	floor_platform.size = Vector2(4000, 40)
	floor_platform.position = Vector2(0, 200)
	add_child_autofree(floor_platform)

	player = PlayerScene.instantiate()
	player.position = Vector2(0, 100)
	add_child_autofree(player)
	sprite = player.get_node("Sprite")


func after_each() -> void:
	for action in ["move_left", "move_right", "jump"]:
		Input.action_release(action)


func _send(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func test_sprite_has_all_animations_with_expected_frames() -> void:
	var frames := sprite.sprite_frames
	assert_eq(frames.get_frame_count(&"idle"), 2)
	assert_eq(frames.get_frame_count(&"run"), 4)
	assert_eq(frames.get_frame_count(&"jump"), 1)
	assert_eq(frames.get_frame_count(&"fall"), 1)
	assert_eq(frames.get_frame_count(&"slash"), 2)
	assert_eq(frames.get_frame_count(&"throw"), 1)
	assert_eq(frames.get_frame_count(&"hurt"), 1)


func test_sprite_matches_collision_size() -> void:
	var frame_size := sprite.sprite_frames.get_frame_texture(&"idle", 0).get_size() * sprite.scale
	assert_eq(frame_size, Vector2(32, 32))


func test_plays_idle_after_landing() -> void:
	await wait_physics_frames(60)
	assert_eq(sprite.animation, &"idle")
	assert_true(sprite.is_playing())


func test_plays_fall_while_dropping() -> void:
	await wait_physics_frames(5)
	assert_eq(sprite.animation, &"fall")


func test_plays_run_and_faces_left_when_moving_left() -> void:
	await wait_physics_frames(60)
	_send("move_left", true)
	await wait_physics_frames(15)
	assert_eq(sprite.animation, &"run")
	assert_true(sprite.flip_h, "sprite should face left")


func test_keeps_facing_left_after_stopping() -> void:
	await wait_physics_frames(60)
	_send("move_left", true)
	await wait_physics_frames(10)
	_send("move_left", false)
	await wait_physics_frames(30)
	assert_eq(sprite.animation, &"idle")
	assert_true(sprite.flip_h)


func test_plays_jump_while_rising() -> void:
	await wait_physics_frames(60)
	_send("jump", true)
	await wait_physics_frames(4)
	assert_eq(sprite.animation, &"jump")

