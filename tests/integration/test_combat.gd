# ABOUTME: Integration tests for player combat: katana slashes and straight-line shuriken throws.
# ABOUTME: Uses the real player, platforms and training dummies with real input actions and physics.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const DummyScene := preload("res://scenes/training_dummy.tscn")

var player: Player
var combat_tuning: CombatTuning


func before_each() -> void:
	var floor_platform: Platform = PlatformScene.instantiate()
	floor_platform.size = Vector2(4000, 40)
	floor_platform.position = Vector2(0, 200)
	add_child_autofree(floor_platform)

	player = PlayerScene.instantiate()
	player.position = Vector2(0, 160)
	add_child_autofree(player)
	combat_tuning = player.combat
	await wait_physics_frames(30)


func after_each() -> void:
	for action in ["move_left", "move_right", "jump", "slash", "throw"]:
		Input.action_release(action)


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


func _shurikens() -> Array[Node]:
	return get_tree().get_nodes_in_group("shurikens")


func _add_dummy(offset_x: float) -> TrainingDummy:
	var dummy: TrainingDummy = DummyScene.instantiate()
	dummy.position = Vector2(player.position.x + offset_x, 176)
	add_child_autofree(dummy)
	return dummy


func _face_left() -> void:
	var event := InputEventAction.new()
	event.action = &"move_left"
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await wait_physics_frames(2)
	event = InputEventAction.new()
	event.action = &"move_left"
	event.pressed = false
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await wait_physics_frames(30)


# --- shuriken ---

func test_throw_spawns_one_shuriken_in_front() -> void:
	await _tap(&"throw")
	await wait_physics_frames(1)
	var stars := _shurikens()
	assert_eq(stars.size(), 1)
	assert_gt(stars[0].global_position.x, player.global_position.x)


func test_shuriken_flies_in_a_straight_horizontal_line() -> void:
	await _tap(&"throw")
	await wait_physics_frames(1)
	var star: Node2D = _shurikens()[0]
	var start_y := star.global_position.y
	var start_x := star.global_position.x
	await wait_physics_frames(10)
	assert_eq(star.global_position.y, start_y)
	assert_gt(star.global_position.x, start_x + 50.0)


func test_shuriken_goes_left_when_facing_left() -> void:
	await _face_left()
	await _tap(&"throw")
	await wait_physics_frames(1)
	var star: Node2D = _shurikens()[0]
	var start_x := star.global_position.x
	await wait_physics_frames(5)
	assert_lt(star.global_position.x, start_x)
	assert_lt(star.global_position.x, player.global_position.x)


func test_shuriken_vanishes_after_its_range() -> void:
	await _tap(&"throw")
	await wait_physics_frames(1)
	var star: Projectile = _shurikens()[0]
	var spawn_x := star.global_position.x - star.traveled
	var final_x := [spawn_x]
	star.tree_exiting.connect(func() -> void: final_x[0] = star.global_position.x)
	await wait_seconds(1.0)
	assert_eq(_shurikens().size(), 0)
	assert_false(is_instance_valid(star), "shuriken should be freed after its range")
	assert_almost_eq(final_x[0] - spawn_x, combat_tuning.shuriken_range, 1.0)


func test_shuriken_damages_dummy_and_is_used_up() -> void:
	var dummy := _add_dummy(150.0)
	await _tap(&"throw")
	await wait_physics_frames(20)
	assert_eq(dummy.hits_taken, 1)
	assert_eq(dummy.hp, dummy.max_hp - combat_tuning.shuriken_damage)
	assert_eq(_shurikens().size(), 0)


func test_shuriken_does_not_reach_dummy_beyond_range() -> void:
	var dummy := _add_dummy(combat_tuning.shuriken_range + 80.0)
	await _tap(&"throw")
	await wait_physics_frames(40)
	assert_eq(dummy.hits_taken, 0)


func test_shuriken_is_stopped_by_walls() -> void:
	var wall: Platform = PlatformScene.instantiate()
	wall.size = Vector2(40, 200)
	wall.position = Vector2(player.position.x + 100.0, 100)
	add_child_autofree(wall)
	var dummy := _add_dummy(160.0)
	await _tap(&"throw")
	await wait_physics_frames(20)
	assert_eq(_shurikens().size(), 0)
	assert_eq(dummy.hits_taken, 0, "the wall should have caught the shuriken")


func test_throw_cooldown_limits_rapid_throws() -> void:
	await _tap(&"throw")
	await _tap(&"throw")
	await wait_physics_frames(1)
	assert_eq(_shurikens().size(), 1)


func test_throw_shows_throw_pose() -> void:
	await _tap(&"throw")
	assert_eq(player.get_node("Sprite").animation, &"throw")


# --- katana ---

func test_slash_damages_dummy_in_front() -> void:
	var dummy := _add_dummy(40.0)
	await _tap(&"slash")
	await wait_physics_frames(5)
	assert_eq(dummy.hits_taken, 1)
	assert_eq(dummy.hp, dummy.max_hp - combat_tuning.slash_damage)


func test_slash_hits_each_target_once_per_swing() -> void:
	var dummy := _add_dummy(40.0)
	await _tap(&"slash")
	await wait_physics_frames(15)
	assert_eq(dummy.hits_taken, 1)


func test_slash_misses_dummy_behind() -> void:
	var dummy := _add_dummy(-40.0)
	await _tap(&"slash")
	await wait_physics_frames(10)
	assert_eq(dummy.hits_taken, 0)


func test_slash_misses_dummy_out_of_reach() -> void:
	var dummy := _add_dummy(140.0)
	await _tap(&"slash")
	await wait_physics_frames(10)
	assert_eq(dummy.hits_taken, 0)


func test_slash_hits_behind_after_turning_around() -> void:
	var dummy := _add_dummy(-40.0)
	await _face_left()
	await _tap(&"slash")
	await wait_physics_frames(5)
	assert_eq(dummy.hits_taken, 1)


func test_second_swing_after_cooldown_hits_again() -> void:
	var dummy := _add_dummy(40.0)
	await _tap(&"slash")
	await wait_seconds(combat_tuning.slash_cooldown + 0.05)
	await _tap(&"slash")
	await wait_physics_frames(5)
	assert_eq(dummy.hits_taken, 2)


func test_slash_shows_pose_and_arc_effect() -> void:
	await _tap(&"slash")
	assert_eq(player.get_node("Sprite").animation, &"slash")
	var arc: AnimatedSprite2D = player.get_node("AttackPivot/SlashArc")
	assert_true(arc.visible)
	assert_true(arc.is_playing())


func test_slash_arc_hides_after_swing() -> void:
	await _tap(&"slash")
	await wait_seconds(0.5)
	assert_false(player.get_node("AttackPivot/SlashArc").visible)
