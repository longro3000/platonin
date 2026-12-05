# ABOUTME: Integration tests for the archer enemy: telegraphed straight-line arrows, range, walls and stagger.
# ABOUTME: Uses the real player, archer, arrow and platform scenes with real physics.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const ArcherScene := preload("res://scenes/archer.tscn")

var player: Player


func before_each() -> void:
	var floor_platform: Platform = PlatformScene.instantiate()
	floor_platform.size = Vector2(4000, 40)
	floor_platform.position = Vector2(0, 200)
	add_child_autofree(floor_platform)

	player = PlayerScene.instantiate()
	player.position = Vector2(0, 164)
	add_child_autofree(player)
	await wait_physics_frames(10)


func after_each() -> void:
	for action in ["move_left", "move_right", "jump", "slash", "throw"]:
		Input.action_release(action)
	_free_leftover_effects()


## Effects and projectiles parent themselves to the test node; free any still alive.
func _free_leftover_effects() -> void:
	for group in ["damage_numbers", "hit_sparks", "arrows", "shurikens"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()


func _spawn(offset_x: float) -> Enemy:
	var archer: Enemy = ArcherScene.instantiate()
	archer.position = Vector2(player.position.x + offset_x, 164)
	add_child_autofree(archer)
	return archer


func _arrows() -> Array[Node]:
	return get_tree().get_nodes_in_group("arrows")


func _tap(action: StringName) -> void:
	var down := InputEventAction.new()
	down.action = action
	down.pressed = true
	Input.parse_input_event(down)
	Input.flush_buffered_events()
	await wait_physics_frames(1)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()


func test_draws_bow_with_warning_before_shooting() -> void:
	var archer := _spawn(300.0)
	await wait_physics_frames(5)
	assert_eq(archer.get_node("Sprite").animation, &"windup")
	assert_true(archer.get_node("Alert").visible)
	assert_eq(_arrows().size(), 0)


func test_shoots_arrow_straight_at_player() -> void:
	var archer := _spawn(300.0)
	await wait_seconds(archer.tuning.windup_time + 0.05)
	assert_eq(_arrows().size(), 1)
	var arrow: Node2D = _arrows()[0]
	var start := arrow.global_position
	await wait_physics_frames(5)
	assert_lt(arrow.global_position.x, start.x, "arrow flies left toward the player")
	assert_eq(arrow.global_position.y, start.y, "arrow flies in a straight line")


func test_arrow_hurts_player() -> void:
	var archer := _spawn(300.0)
	await wait_seconds(archer.tuning.windup_time + 0.9)
	assert_eq(player.health.hp, player.health.max_hp - archer.tuning.damage)
	assert_eq(_arrows().size(), 0, "arrow is used up on hit")


func test_wall_blocks_arrows() -> void:
	var archer := _spawn(300.0)
	await wait_seconds(archer.tuning.windup_time + 0.02)
	assert_eq(_arrows().size(), 1, "arrow is in flight")
	# The wall goes up after the shot; a wall already there would simply hide the player.
	var wall: Platform = PlatformScene.instantiate()
	wall.size = Vector2(40, 200)
	wall.position = Vector2(150, 100)
	add_child_autofree(wall)
	await wait_seconds(0.9)
	assert_eq(player.health.hp, player.health.max_hp)
	assert_eq(_arrows().size(), 0, "the wall stopped the arrow")


func test_does_not_shoot_player_beyond_its_sight() -> void:
	var archer := _spawn(archer_sight_beyond())
	await wait_seconds(1.5)
	assert_eq(_arrows().size(), 0)
	assert_eq(archer.health.hp, archer.tuning.max_hp)


func archer_sight_beyond() -> float:
	var tuning: EnemyTuning = load("res://resources/archer_tuning.tres")
	return tuning.sight_range + tuning.patrol_distance + 60.0


func test_arrow_vanishes_after_its_range() -> void:
	var archer := _spawn(300.0)
	await wait_seconds(archer.tuning.windup_time + 0.02)
	var arrow: Projectile = _arrows()[0]
	player.respawn_at(Vector2(0, -400))
	var spawn_x := arrow.global_position.x + arrow.traveled
	var final_x := [spawn_x]
	arrow.tree_exiting.connect(func() -> void: final_x[0] = arrow.global_position.x)
	await wait_seconds(1.5)
	assert_false(is_instance_valid(arrow))
	assert_almost_eq(spawn_x - final_x[0], archer.tuning.projectile_range, 1.0)


func test_shuriken_staggers_archer_out_of_its_shot() -> void:
	var archer := _spawn(200.0)
	await _tap(&"throw")
	await wait_seconds(0.75)
	assert_eq(archer.health.hp, archer.tuning.max_hp - player.combat.shuriken_damage)
	assert_eq(_arrows().size(), 0, "the hit interrupted the draw")
	assert_eq(player.health.hp, player.health.max_hp)
