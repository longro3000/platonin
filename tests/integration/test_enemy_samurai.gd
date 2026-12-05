# ABOUTME: Integration tests for the samurai enemy: facing, telegraphed melee slash, taking hits and defeat.
# ABOUTME: Uses the real player, samurai and platform scenes with real physics.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const SamuraiScene := preload("res://scenes/samurai.tscn")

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


func _spawn(offset_x: float) -> Enemy:
	var samurai: Enemy = SamuraiScene.instantiate()
	samurai.position = Vector2(player.position.x + offset_x, 164)
	add_child_autofree(samurai)
	watch_signals(samurai)
	return samurai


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


func test_faces_the_player() -> void:
	var samurai := _spawn(150.0)
	await wait_physics_frames(2)
	assert_true(samurai.get_node("Sprite").flip_h, "player is to the left, so the samurai faces left")


func test_shows_warning_while_winding_up() -> void:
	var samurai := _spawn(48.0)
	await wait_physics_frames(5)
	assert_eq(samurai.get_node("Sprite").animation, &"windup")
	assert_true(samurai.get_node("Alert").visible)


func test_player_is_safe_during_the_telegraph() -> void:
	_spawn(48.0)
	await wait_seconds(0.25)
	assert_eq(player.health.hp, player.health.max_hp)


func test_slash_hurts_player_after_windup() -> void:
	var samurai := _spawn(48.0)
	await wait_seconds(samurai.tuning.windup_time + 0.15)
	assert_eq(player.health.hp, player.health.max_hp - samurai.tuning.damage)


func test_slash_knocks_player_away() -> void:
	var samurai := _spawn(48.0)
	var start_x := player.position.x
	await wait_seconds(samurai.tuning.windup_time + 0.2)
	assert_lt(player.position.x, start_x, "samurai is on the right, so the player is pushed left")


func test_slash_shows_red_arc() -> void:
	var samurai := _spawn(48.0)
	var arc: AnimatedSprite2D = samurai.get_node("AttackPivot/SlashArc")
	assert_false(arc.visible, "no arc before the strike")
	for i in 90:
		if samurai.brain.is_attacking():
			break
		await wait_physics_frames(1)
	assert_true(samurai.brain.is_attacking(), "samurai should strike within 1.5s")
	assert_true(arc.visible)
	assert_true(arc.is_playing())


func test_ignores_player_beyond_its_sight() -> void:
	var tuning: EnemyTuning = load("res://resources/samurai_tuning.tres")
	_spawn(tuning.sight_range + tuning.patrol_distance + 60.0)
	await wait_seconds(1.2)
	assert_eq(player.health.hp, player.health.max_hp)


func test_player_katana_hurts_samurai_with_effects() -> void:
	var samurai := _spawn(40.0)
	await _tap(&"slash")
	await wait_physics_frames(2)
	assert_eq(samurai.health.hp, samurai.tuning.max_hp - player.combat.slash_damage)
	var flash: float = samurai.get_node("Sprite").material.get_shader_parameter("flash")
	assert_gt(flash, 0.0, "samurai flashes white when hit")
	var numbers := get_tree().get_nodes_in_group("damage_numbers")
	assert_eq(numbers.size(), 1)
	assert_eq(numbers[0].text, str(player.combat.slash_damage))
	assert_gt(get_tree().get_nodes_in_group("hit_sparks").size(), 0)


func test_armored_samurai_keeps_swinging_when_hit() -> void:
	var samurai := _spawn(40.0)
	await _tap(&"slash")
	await wait_seconds(samurai.tuning.windup_time + 0.15)
	assert_lt(player.health.hp, player.health.max_hp)


func test_defeated_samurai_fades_out_and_is_removed() -> void:
	var samurai := _spawn(150.0)
	samurai.take_hit(100, 1.0)
	assert_signal_emitted(samurai, "defeated")
	await wait_physics_frames(2)
	assert_false(samurai.monitorable, "defeated enemies are no longer targets")
	await wait_seconds(1.0)
	assert_false(is_instance_valid(samurai))


func test_defeated_samurai_never_attacks() -> void:
	var samurai := _spawn(48.0)
	samurai.take_hit(100, 1.0)
	await wait_seconds(1.0)
	assert_eq(player.health.hp, player.health.max_hp)
