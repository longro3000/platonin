# ABOUTME: Integration tests for the player getting hurt in the real level: HUD hearts, knockback, i-frames,
# ABOUTME: hit effects (flash, damage number, screen shake, hurt pose) and death respawn.
extends GutTest

const MainScene := preload("res://scenes/main.tscn")

var level: Level
var player: Player


func before_each() -> void:
	level = MainScene.instantiate()
	add_child_autofree(level)
	player = level.player
	watch_signals(level)
	await wait_physics_frames(30)


func _full_hearts() -> int:
	return level.get_node("HUD/HealthBar").full_hearts()


func test_starts_with_full_health_on_the_hud() -> void:
	assert_eq(player.health.hp, player.health.max_hp)
	assert_eq(_full_hearts(), player.health.max_hp)


func test_hit_removes_a_heart() -> void:
	player.take_hit(1, -1.0)
	assert_eq(player.health.hp, player.health.max_hp - 1)
	assert_eq(_full_hearts(), player.health.max_hp - 1)


func test_hit_knocks_player_back_and_up() -> void:
	player.take_hit(1, 1.0)
	assert_gt(player.velocity.x, 0.0)
	assert_lt(player.velocity.y, 0.0)


func test_invulnerable_right_after_a_hit() -> void:
	player.take_hit(1, 1.0)
	player.take_hit(1, 1.0)
	assert_eq(player.health.hp, player.health.max_hp - 1)


func test_can_be_hurt_again_after_invulnerability() -> void:
	player.take_hit(1, 1.0)
	await wait_seconds(player.combat.invulnerable_time + 0.1)
	player.take_hit(1, 1.0)
	assert_eq(player.health.hp, player.health.max_hp - 2)


func test_blinks_while_invulnerable_then_stops() -> void:
	player.take_hit(1, 1.0)
	var sprite: AnimatedSprite2D = player.get_node("Sprite")
	var dimmed := false
	for i in 12:
		await wait_physics_frames(1)
		dimmed = dimmed or sprite.modulate.a < 1.0
	assert_true(dimmed, "sprite should blink during i-frames")
	await wait_seconds(player.combat.invulnerable_time)
	assert_eq(sprite.modulate.a, 1.0)


func test_hit_flashes_and_shows_damage_number() -> void:
	player.take_hit(1, 1.0)
	var flash: float = player.get_node("Sprite").material.get_shader_parameter("flash")
	assert_gt(flash, 0.0)
	var numbers := get_tree().get_nodes_in_group("damage_numbers")
	assert_eq(numbers.size(), 1)
	assert_eq(numbers[0].text, "1")


func test_hit_shows_hurt_pose() -> void:
	player.take_hit(1, 1.0)
	await wait_physics_frames(1)
	assert_eq(player.get_node("Sprite").animation, &"hurt")


func test_hit_shakes_camera_then_settles() -> void:
	var camera: Camera2D = player.get_node("Camera2D")
	player.take_hit(1, 1.0)
	await wait_physics_frames(2)
	assert_ne(camera.offset, Vector2.ZERO)
	await wait_seconds(1.0)
	assert_eq(camera.offset, Vector2.ZERO)


func test_death_respawns_with_full_health() -> void:
	player.respawn_at(Vector2(300, 560))
	await wait_physics_frames(5)
	player.take_hit(player.health.max_hp, 1.0)
	await wait_physics_frames(2)
	assert_signal_emitted(level, "respawned")
	assert_almost_eq(player.global_position.x, level.spawn_point.global_position.x, 2.0)
	assert_eq(player.health.hp, player.health.max_hp)
	assert_eq(_full_hearts(), player.health.max_hp)
