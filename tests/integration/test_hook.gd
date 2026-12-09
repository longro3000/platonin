# ABOUTME: Integration tests for the Hook (I), learned from Kagari: it catches the nearest ring or foe the way Hopmaru
# ABOUTME: faces (or overhead with Up), swings him from a ring till Jump lets go, and pulls him to a foe to strike it.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const RingScene := preload("res://scenes/hook_ring.tscn")
const SamuraiScene := preload("res://scenes/samurai.tscn")
const FLOOR_Y := 600.0
const STAND_Y := FLOOR_Y - 16.0
const ACTIONS := ["move_left", "move_right", "move_up", "move_down", "jump", "dash", "hook"]
const LEDGE_Y := STAND_Y - 200.0

var player: Player


func before_each() -> void:
	var ground: Platform = PlatformScene.instantiate()
	ground.size = Vector2(3000, 40)
	ground.position = Vector2(0, FLOOR_Y + 20.0)
	add_child_autofree(ground)
	player = PlayerScene.instantiate()
	player.position = Vector2(0, STAND_Y)
	add_child_autofree(player)
	await wait_physics_frames(4)


func after_each() -> void:
	for action in ACTIONS:
		Input.action_release(action)
	for group in ["damage_numbers", "hit_sparks", "dash_shadows"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()


func _ring(at: Vector2) -> HookRing:
	var ring: HookRing = RingScene.instantiate()
	ring.position = at
	add_child_autofree(ring)
	return ring


func _send(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(action: StringName) -> void:
	_send(action, true)
	await wait_physics_frames(1)
	_send(action, false)


func _hook() -> void:
	player.learn_skill(&"hook")
	await _tap(&"hook")
	await wait_physics_frames(1)


func test_before_he_learns_it_the_hook_does_nothing() -> void:
	_ring(Vector2(150, STAND_Y - 150))
	await _tap(&"hook")
	await wait_physics_frames(5)
	assert_false(player.is_swinging())


func test_the_hook_catches_a_ring_ahead_reels_him_in_and_he_swings_a_rope_s_length_from_it() -> void:
	var ring := _ring(Vector2(150, STAND_Y - 150))
	await _hook()
	assert_true(player.is_swinging())
	await wait_physics_frames(20)
	assert_true(player.is_swinging())
	assert_almost_eq(player.global_position.distance_to(ring.anchor()), player.tuning.hook_rope_length, 2.0)
	assert_gt(player.global_position.x, 0.0, "swinging toward the ring")


func test_jump_lets_go_with_the_swing_s_speed() -> void:
	_ring(Vector2(150, STAND_Y - 150))
	await _hook()
	await wait_physics_frames(15)
	var swinging := player.velocity
	await _tap(&"jump")
	await wait_physics_frames(1)
	assert_false(player.is_swinging())
	assert_gt(player.velocity.x, 0.0)
	assert_almost_eq(player.velocity.x, swinging.x, 120.0, "he flies on the way he swung")


func test_up_aims_the_hook_overhead() -> void:
	_ring(Vector2(180, STAND_Y - 20))
	var above := _ring(Vector2(20, STAND_Y - 200))
	_send(&"move_up", true)
	await _hook()
	assert_true(player.is_swinging())
	assert_eq(player.hooked_ring(), above)


func test_up_and_the_hook_pressed_together_keep_hold_of_the_ring() -> void:
	var above := _ring(Vector2(40, STAND_Y - 200))
	player.learn_skill(&"hook")
	_send(&"move_up", true)
	_send(&"jump", true)
	_send(&"hook", true)
	await wait_physics_frames(1)
	_send(&"hook", false)
	_send(&"jump", false)
	_send(&"move_up", false)
	await wait_physics_frames(2)
	assert_true(player.is_swinging(), "the jump that comes with Up must not let go of the ring it caught")
	assert_eq(player.hooked_ring(), above)


func test_the_ring_the_hook_would_catch_glows() -> void:
	player.learn_skill(&"hook")
	var near := _ring(Vector2(150, STAND_Y - 150))
	var behind := _ring(Vector2(-150, STAND_Y - 150))
	await wait_physics_frames(2)
	assert_true(near.lit)
	assert_false(behind.lit)


func test_a_press_just_before_a_ring_comes_into_reach_still_catches_it() -> void:
	player.learn_skill(&"hook")
	await _tap(&"hook")
	await wait_physics_frames(4)
	assert_false(player.is_swinging(), "nothing in reach yet")
	var ring := _ring(Vector2(150, STAND_Y - 150))
	await wait_physics_frames(2)
	assert_true(player.is_swinging(), "the press keeps looking for a ring for hook_catch_window")
	assert_eq(player.hooked_ring(), ring)


func test_a_press_older_than_the_catch_window_catches_nothing() -> void:
	player.learn_skill(&"hook")
	await _tap(&"hook")
	await wait_seconds(player.tuning.hook_catch_window + 0.1)
	_ring(Vector2(150, STAND_Y - 150))
	await wait_physics_frames(2)
	assert_false(player.is_swinging())


func test_with_no_catch_window_a_press_still_catches_what_is_in_reach_right_then() -> void:
	var tuning: MovementTuning = player.tuning.duplicate()
	tuning.hook_catch_window = 0.0
	player.tuning = tuning
	_ring(Vector2(150, STAND_Y - 150))
	await _hook()
	assert_true(player.is_swinging())


func test_a_press_mid_swing_catches_the_next_ring_as_it_comes_into_reach() -> void:
	var first := _ring(Vector2(150, STAND_Y - 150))
	await _hook()
	assert_eq(player.hooked_ring(), first)
	await _tap(&"hook")
	await wait_physics_frames(3)
	assert_eq(player.hooked_ring(), first, "no other ring in reach yet")
	var next := _ring(Vector2(player.global_position.x + 150.0, player.global_position.y - 100.0))
	await wait_physics_frames(2)
	assert_eq(player.hooked_ring(), next, "the press carries over to the next ring")


func test_out_of_reach_the_hook_catches_nothing() -> void:
	_ring(Vector2(player.tuning.hook_reach + 60.0, STAND_Y - 60))
	await _hook()
	assert_false(player.is_swinging())


func test_the_hook_pulls_him_to_a_foe_and_strikes_it() -> void:
	var samurai: Enemy = SamuraiScene.instantiate()
	var tuning: EnemyTuning = samurai.tuning.duplicate()
	tuning.patrol_distance = 0.0
	tuning.max_hp = 20
	samurai.tuning = tuning
	samurai.position = Vector2(200, STAND_Y)
	add_child_autofree(samurai)
	await wait_physics_frames(2)
	await _hook()
	assert_true(player.is_hook_pulling())
	await wait_seconds(0.5)
	assert_false(player.is_hook_pulling())
	assert_lt(samurai.health.hp, 20, "struck")
	assert_gt(player.global_position.x, 120.0, "pulled over to it")


func test_a_swing_into_a_wall_ends_it() -> void:
	var wall: Platform = PlatformScene.instantiate()
	wall.size = Vector2(40, 400)
	wall.position = Vector2(200, FLOOR_Y - 200)
	add_child_autofree(wall)
	_ring(Vector2(130, STAND_Y - 140))
	await _hook()
	assert_true(player.is_swinging())
	await wait_seconds(1.0)
	assert_false(player.is_swinging())


## A one-way ledge 160px wide that the Hook sees through, with Hopmaru standing on it.
func _stand_on_see_through_ledge() -> StaticBody2D:
	var ledge := StaticBody2D.new()
	ledge.collision_layer = Combat.WORLD_LAYER
	ledge.position = Vector2(0, LEDGE_Y + 8.0)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(160, 16)
	shape.shape = rect
	shape.one_way_collision = true
	ledge.add_child(shape)
	ledge.add_to_group(Player.SEE_THROUGH_GROUP)
	add_child_autofree(ledge)
	player.position = Vector2(0, LEDGE_Y - 20.0)
	player.velocity = Vector2.ZERO
	await wait_physics_frames(10)
	return ledge


func _foe_below(x: float) -> Enemy:
	var samurai: Enemy = SamuraiScene.instantiate()
	var tuning: EnemyTuning = samurai.tuning.duplicate()
	tuning.patrol_distance = 0.0
	tuning.max_hp = 20
	samurai.tuning = tuning
	samurai.position = Vector2(x, STAND_Y)
	add_child_autofree(samurai)
	await wait_physics_frames(2)
	return samurai


func test_down_aims_the_hook_straight_below() -> void:
	var ledge := await _stand_on_see_through_ledge()
	assert_eq(player.standing_on(), ledge)
	_ring(Vector2(0, LEDGE_Y + 150.0))
	watch_signals(player)
	await _hook()
	assert_signal_not_emitted(player, "hooked", "facing right, Down not held")
	_send(&"move_down", true)
	await _hook()
	assert_signal_emitted(player, "hooked")
	await wait_physics_frames(5)
	assert_true(player.is_swinging(), "the ledge doesn't snag the swing")


func test_down_from_a_see_through_ledge_pulls_him_down_onto_a_foe_and_strikes_it() -> void:
	await _stand_on_see_through_ledge()
	var samurai := await _foe_below(30.0)
	_send(&"move_down", true)
	await _hook()
	assert_true(player.is_hook_pulling())
	await wait_seconds(0.5)
	assert_lt(samurai.health.hp, 20, "struck")
	assert_gt(player.global_position.y, LEDGE_Y + 16.0, "pulled down through the ledge")


func test_a_solid_floor_under_him_still_blocks_the_hook() -> void:
	var rock: Platform = PlatformScene.instantiate()
	rock.size = Vector2(300, 40)
	rock.position = Vector2(0, LEDGE_Y + 20.0)
	add_child_autofree(rock)
	player.position = Vector2(0, LEDGE_Y - 20.0 - 16.0)
	await wait_physics_frames(10)
	assert_eq(player.standing_on(), rock)
	await _foe_below(0.0)
	_send(&"move_down", true)
	await _hook()
	assert_false(player.is_hook_pulling())


func test_after_a_pull_through_a_ledge_he_can_land_on_it_again() -> void:
	var ledge := await _stand_on_see_through_ledge()
	var samurai := await _foe_below(30.0)
	_send(&"move_down", true)
	await _hook()
	await wait_seconds(1.0)
	samurai.queue_free()
	_send(&"move_down", false)
	assert_ne(player.standing_on(), ledge)
	assert_eq(player.get_collision_exceptions().size(), 0, "the ledge solid again")
	player.global_position = Vector2(0, LEDGE_Y + 60.0)
	player.velocity = Vector2(0, -1500.0)
	await wait_seconds(1.5)
	assert_eq(player.standing_on(), ledge)


func test_up_still_wins_over_down() -> void:
	_ring(Vector2(20, STAND_Y - 200))
	var below := _ring(Vector2(0, STAND_Y + 100.0))
	below.stalk_height = 0.0
	_send(&"move_up", true)
	_send(&"move_down", true)
	await _hook()
	assert_true(player.is_swinging())
	assert_ne(player.hooked_ring(), below)


func test_a_respawn_in_the_middle_of_a_pull_makes_the_ledge_solid_again() -> void:
	await _stand_on_see_through_ledge()
	await _foe_below(30.0)
	_send(&"move_down", true)
	await _hook()
	assert_true(player.is_hook_pulling())
	assert_eq(player.get_collision_exceptions().size(), 1, "passing through the ledge")
	player.respawn_at(Vector2(0, STAND_Y))
	assert_eq(player.get_collision_exceptions().size(), 0)


func test_after_a_swing_from_a_ledge_ends_he_can_land_on_it_again() -> void:
	var ledge := await _stand_on_see_through_ledge()
	_ring(Vector2(0, LEDGE_Y + 150.0))
	_send(&"move_down", true)
	await _hook()
	_send(&"move_down", false)
	assert_true(player.is_swinging())
	assert_eq(player.get_collision_exceptions().size(), 1, "passing through the ledge")
	_send(&"jump", true)
	await wait_physics_frames(2)
	_send(&"jump", false)
	assert_false(player.is_swinging())
	assert_eq(player.get_collision_exceptions().size(), 0, "the ledge solid again")
	player.global_position = Vector2(0, LEDGE_Y + 60.0)
	player.velocity = Vector2(0, -1500.0)
	await wait_seconds(1.5)
	assert_eq(player.standing_on(), ledge)
