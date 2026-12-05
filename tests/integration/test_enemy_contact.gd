# ABOUTME: Integration tests for contact damage: touching a living enemy costs a heart and knocks Hopmaru away,
# ABOUTME: i-frames limit it to one heart per touch, and lingering inside an enemy hurts again once they end.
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


## An enemy that never notices, approaches or attacks the player, so only touching it can do damage.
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


func test_both_enemies_deal_one_heart_on_contact() -> void:
	assert_eq((load("res://resources/samurai_tuning.tres") as EnemyTuning).contact_damage, 1)
	assert_eq((load("res://resources/archer_tuning.tres") as EnemyTuning).contact_damage, 1)


func test_walking_into_a_samurai_costs_a_heart() -> void:
	_spawn_blind(SamuraiScene, 80.0)
	_hold(&"move_right", true)
	await wait_seconds(0.4)
	assert_eq(player.health.hp, player.health.max_hp - 1)


func test_walking_into_an_archer_costs_a_heart() -> void:
	_spawn_blind(ArcherScene, 80.0)
	_hold(&"move_right", true)
	await wait_seconds(0.4)
	assert_eq(player.health.hp, player.health.max_hp - 1)


func test_contact_knocks_player_away_from_the_enemy() -> void:
	_spawn_blind(SamuraiScene, 80.0)
	_hold(&"move_right", true)
	for i in 30:
		await wait_physics_frames(1)
		if player.health.hp < player.health.max_hp:
			break
	assert_lt(player.velocity.x, 0.0, "enemy is on the right, so the player is pushed left")
	assert_lt(player.velocity.y, 0.0, "and up")


func test_one_touch_costs_only_one_heart() -> void:
	_spawn_blind(SamuraiScene, 80.0)
	_hold(&"move_right", true)
	await wait_seconds(0.8)
	assert_eq(player.health.hp, player.health.max_hp - 1, "i-frames cover passing through the enemy")


func test_staying_inside_an_enemy_hurts_again_after_invulnerability() -> void:
	var samurai := _spawn_blind(SamuraiScene, 300.0)
	player.take_hit(1, 1.0)
	await wait_seconds(player.combat.hurt_stun_time + 0.05)
	player.respawn_at(Vector2(samurai.position.x, STAND_Y))
	await wait_seconds(player.combat.invulnerable_time)
	assert_eq(player.health.hp, player.health.max_hp - 2)


func test_landing_on_an_enemy_head_hurts() -> void:
	_spawn_blind(SamuraiScene, 200.0)
	player.respawn_at(Vector2(200.0, 60.0))
	await wait_seconds(0.5)
	assert_eq(player.health.hp, player.health.max_hp - 1)


func test_contact_shows_the_usual_hit_effects() -> void:
	_spawn_blind(SamuraiScene, 80.0)
	_hold(&"move_right", true)
	await wait_seconds(0.4)
	assert_gt(get_tree().get_nodes_in_group("damage_numbers").size(), 0)


func test_defeated_enemy_is_harmless_to_touch() -> void:
	var samurai := _spawn_blind(SamuraiScene, 80.0)
	samurai.take_hit(100, 1.0)
	await wait_physics_frames(2)
	_hold(&"move_right", true)
	await wait_seconds(0.5)
	assert_eq(player.health.hp, player.health.max_hp)


func test_standing_near_an_enemy_is_safe() -> void:
	_spawn_blind(SamuraiScene, 50.0)
	await wait_seconds(0.5)
	assert_eq(player.health.hp, player.health.max_hp)
