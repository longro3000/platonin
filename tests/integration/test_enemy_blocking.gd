# ABOUTME: Integration tests for solid enemies: living enemies block Hopmaru's path, and a hit that knocks him back
# ABOUTME: lets him pass through enemies for a short window (longer if he is still inside one when it ends).
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const SamuraiScene := preload("res://scenes/samurai.tscn")
const ArcherScene := preload("res://scenes/archer.tscn")
const STAND_Y := 164.0
## Player body (32px wide) and enemy body (28px wide) touch when their centers are this far apart.
const TOUCH_DISTANCE := 30.0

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
	for action in ["move_left", "move_right", "jump", "slash", "throw"]:
		Input.action_release(action)
	for group in ["damage_numbers", "hit_sparks", "arrows", "shurikens"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()


## harmless_to_touch turns off contact damage, which would otherwise knock the player back before he could
## press against the enemy. Tuning changes happen before add_child because the brain keeps its starting tuning.
func _spawn(scene: PackedScene, x: float, harmless_to_touch := false, keep_away := -1.0) -> Enemy:
	var enemy: Enemy = scene.instantiate()
	enemy.tuning = enemy.tuning.duplicate()
	if harmless_to_touch:
		enemy.tuning.contact_damage = 0
	if keep_away >= 0.0:
		enemy.tuning.keep_away = keep_away
	enemy.position = Vector2(x, STAND_Y)
	add_child_autofree(enemy)
	return enemy


func _hold(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func test_combat_tuning_gives_half_a_second_to_pass_through() -> void:
	assert_eq(player.combat.pass_through_time, 0.5)


func test_living_samurai_blocks_the_player() -> void:
	var samurai := _spawn(SamuraiScene, 80.0, true)
	_hold(&"move_right", true)
	await wait_seconds(0.4)
	assert_lte(player.position.x, samurai.position.x - TOUCH_DISTANCE + 1.0)


func test_living_archer_blocks_the_player() -> void:
	var archer := _spawn(ArcherScene, 80.0, true, 0.0)  # no backing away, so it stands still
	_hold(&"move_right", true)
	await wait_seconds(0.4)
	assert_lte(player.position.x, archer.position.x - TOUCH_DISTANCE + 1.0)


func test_player_is_solid_to_enemies_until_hit() -> void:
	assert_false(player.passes_through_enemies())


func test_hit_lets_player_walk_through_enemies() -> void:
	var samurai := _spawn(SamuraiScene, 50.0)
	await wait_physics_frames(2)
	player.take_hit(1, 1.0)
	assert_true(player.passes_through_enemies())
	await wait_seconds(player.combat.hurt_stun_time)
	_hold(&"move_right", true)
	await wait_physics_frames(30)
	assert_gt(player.position.x, samurai.position.x + TOUCH_DISTANCE, "walked through to the far side")


func test_pass_through_ends_after_its_window() -> void:
	_spawn(SamuraiScene, 1500.0)
	player.take_hit(1, 1.0)
	await wait_seconds(player.combat.pass_through_time - 0.1)
	assert_true(player.passes_through_enemies())
	await wait_seconds(0.2)
	assert_false(player.passes_through_enemies())


func test_pass_through_lasts_while_still_inside_an_enemy() -> void:
	var samurai := _spawn(SamuraiScene, 300.0)
	player.take_hit(1, 1.0)
	await wait_seconds(player.combat.hurt_stun_time + 0.05)
	player.respawn_at(Vector2(samurai.position.x, STAND_Y))
	await wait_seconds(player.combat.pass_through_time)
	assert_true(player.passes_through_enemies(), "still overlapping, so not solid yet")
	assert_almost_eq(player.position.x, samurai.position.x, 2.0, "not shoved out of the enemy")
	player.respawn_at(Vector2(samurai.position.x - 100.0, STAND_Y))
	await wait_physics_frames(3)
	assert_false(player.passes_through_enemies(), "solid again once clear")


func test_defeated_enemy_stops_blocking() -> void:
	var samurai := _spawn(SamuraiScene, 80.0)
	samurai.take_hit(100, 1.0)
	await wait_physics_frames(2)
	_hold(&"move_right", true)
	await wait_seconds(0.6)
	assert_gt(player.position.x, 80.0 + TOUCH_DISTANCE)


func test_solid_body_follows_a_walking_enemy() -> void:
	player.respawn_at(Vector2(-1500, STAND_Y))
	var samurai := _spawn(SamuraiScene, 300.0)
	await wait_seconds(0.5)
	var body: AnimatableBody2D = samurai.get_node("Body")
	var physics_x := PhysicsServer2D.body_get_direct_state(body.get_rid()).transform.origin.x
	assert_ne(samurai.position.x, 300.0, "samurai patrolled")
	assert_almost_eq(physics_x, samurai.position.x, 1.0, "the physics body moves with the samurai")


func test_enemy_bodies_do_not_stop_arrows() -> void:
	# A blind, stationary samurai stands between the archer and the player as an obstacle.
	var obstacle: Enemy = SamuraiScene.instantiate()
	obstacle.tuning = obstacle.tuning.duplicate()
	obstacle.tuning.sight_range = 0.0
	obstacle.tuning.patrol_distance = 0.0
	obstacle.position = Vector2(150, STAND_Y)
	add_child_autofree(obstacle)
	var archer := _spawn(ArcherScene, 300.0)
	await wait_physics_frames(2)
	assert_eq(obstacle.get_node("Body").collision_layer, Combat.ENEMY_BODY_LAYER)
	await wait_seconds(archer.tuning.windup_time + 0.9)
	assert_eq(player.health.hp, player.health.max_hp - archer.tuning.damage, "arrow flew past the samurai")
