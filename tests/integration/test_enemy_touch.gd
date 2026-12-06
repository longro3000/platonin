# ABOUTME: Integration tests for touching enemies: bumping into, standing against or landing on a foe never costs a
# ABOUTME: heart; only a foe's attacks hurt Hopmaru. Foes stay solid and block him.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const SamuraiScene := preload("res://scenes/samurai.tscn")
const ArcherScene := preload("res://scenes/archer.tscn")
const STAND_Y := 164.0

var player: Player


func before_each() -> void:
	var floor_platform: Platform = PlatformScene.instantiate()
	floor_platform.size = Vector2(4000, 40)
	floor_platform.position = Vector2(0, 200)
	add_child_autofree(floor_platform)
	player = PlayerScene.instantiate()
	player.position = Vector2(0, STAND_Y)
	add_child_autofree(player)
	await wait_physics_frames(10)


func after_each() -> void:
	for action in ["move_left", "move_right", "jump"]:
		Input.action_release(action)
	for group in ["damage_numbers", "hit_sparks", "arrows", "shurikens"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()


## An enemy that never notices, approaches or attacks the player, so only touching it could do damage.
func _spawn_blind(scene: PackedScene, x: float, y: float = STAND_Y) -> Enemy:
	var enemy: Enemy = scene.instantiate()
	enemy.tuning = enemy.tuning.duplicate()
	enemy.tuning.sight_range = 0.0
	enemy.tuning.patrol_distance = 0.0
	enemy.tuning.attack_range = -1.0
	enemy.position = Vector2(x, y)
	add_child_autofree(enemy)
	return enemy


func _hold(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func test_walking_into_a_samurai_is_harmless() -> void:
	_spawn_blind(SamuraiScene, 80.0)
	_hold(&"move_right", true)
	await wait_seconds(0.8)
	assert_eq(player.health.hp, player.health.max_hp)


func test_walking_into_an_archer_is_harmless() -> void:
	_spawn_blind(ArcherScene, 80.0)
	_hold(&"move_right", true)
	await wait_seconds(0.8)
	assert_eq(player.health.hp, player.health.max_hp)


func test_a_samurai_still_blocks_hopmaru() -> void:
	var samurai := _spawn_blind(SamuraiScene, 80.0)
	_hold(&"move_right", true)
	await wait_seconds(0.8)
	assert_lt(player.global_position.x, samurai.global_position.x, "pressed against him, not through him")
	assert_eq(player.velocity.y, 0.0, "never knocked back")


func test_standing_inside_an_enemy_is_harmless() -> void:
	var samurai := _spawn_blind(SamuraiScene, 300.0)
	player.respawn_at(Vector2(samurai.position.x, STAND_Y))
	await wait_seconds(1.5)
	assert_eq(player.health.hp, player.health.max_hp)


func test_landing_on_an_enemy_head_is_harmless() -> void:
	_spawn_blind(SamuraiScene, 200.0)
	player.respawn_at(Vector2(200.0, 60.0))
	await wait_seconds(0.5)
	assert_eq(player.health.hp, player.health.max_hp)


func test_a_samurai_slash_still_hurts() -> void:
	var samurai: Enemy = SamuraiScene.instantiate()
	samurai.position = Vector2(60.0, STAND_Y)
	add_child_autofree(samurai)
	await wait_seconds(1.2)
	assert_eq(player.health.hp, player.health.max_hp - 1)
