# ABOUTME: Integration tests for sneak attacks: a foe notices Hopmaru only ahead of it, on its eye line; melee hits on a
# ABOUTME: foe that hasn't noticed him do double damage (shuriken never do), and any hit it survives makes it aware.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const SamuraiScene := preload("res://scenes/samurai.tscn")
const NinjaScene := preload("res://scenes/rope_ninja.tscn")
const DummyScene := preload("res://scenes/training_dummy.tscn")
const FLOOR_Y := 200.0

var player: Player


func before_each() -> void:
	var ground: Platform = PlatformScene.instantiate()
	ground.size = Vector2(3000, 40)
	ground.position = Vector2(0, FLOOR_Y + 20.0)
	add_child_autofree(ground)
	player = PlayerScene.instantiate()
	player.position = Vector2(600, FLOOR_Y - 16.0)
	add_child_autofree(player)
	await wait_physics_frames(4)


func after_each() -> void:
	for action in ["move_left", "move_right", "jump", "slash", "throw", "move_down"]:
		Input.action_release(action)
	for group in ["damage_numbers", "hit_sparks", "dash_shadows"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()


## A samurai standing guard at x (no patrol, so he keeps facing left, the way every foe starts out).
func _samurai(x: float, max_hp: int = 4) -> Enemy:
	var samurai: Enemy = SamuraiScene.instantiate()
	var tuning: EnemyTuning = samurai.tuning.duplicate()
	tuning.patrol_distance = 0.0
	tuning.max_hp = max_hp
	samurai.tuning = tuning
	samurai.position = Vector2(x, FLOOR_Y - 16.0)
	add_child_autofree(samurai)
	watch_signals(samurai)
	return samurai


func _stand_at(x: float) -> void:
	player.respawn_at(Vector2(x, FLOOR_Y - 16.0))
	await wait_physics_frames(2)


func _tap(action: StringName) -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await wait_physics_frames(1)


## Turns Hopmaru to face left without moving him far.
func _face_left() -> void:
	Input.action_press("move_left")
	await wait_physics_frames(1)
	Input.action_release("move_left")
	await wait_physics_frames(2)


func _numbers() -> Array:
	return get_tree().get_nodes_in_group("damage_numbers").map(func(n: Label) -> String: return n.text)


# --- noticing ---

func test_a_samurai_never_notices_hopmaru_behind_it() -> void:
	var samurai := _samurai(0.0)
	await _stand_at(60.0)
	await wait_seconds(1.0)
	assert_false(samurai.brain.aware)
	assert_eq(samurai.brain.state, EnemyBrain.State.IDLE, "no wind-up at his back")
	assert_eq(player.health.hp, player.health.max_hp)
	assert_true(samurai.get_node("Sprite").flip_h, "still facing away, to the left")


func test_a_samurai_notices_hopmaru_ahead_of_it() -> void:
	var samurai := _samurai(0.0)
	await _stand_at(-200.0)
	await wait_physics_frames(3)
	assert_true(samurai.brain.aware)


func test_once_aware_a_samurai_tracks_hopmaru_behind_it() -> void:
	var samurai := _samurai(0.0)
	await _stand_at(-200.0)
	await wait_physics_frames(3)
	await _stand_at(80.0)
	await wait_physics_frames(3)
	assert_true(samurai.brain.aware)
	assert_false(samurai.get_node("Sprite").flip_h, "turned around to face him")


# --- sneak attacks ---

func test_a_katana_slash_from_behind_is_a_sneak_attack_for_double_damage() -> void:
	var samurai := _samurai(0.0)
	await _stand_at(40.0)
	await _face_left()
	assert_false(samurai.brain.aware, "still hasn't noticed him")
	await _tap(&"slash")
	await wait_physics_frames(3)
	assert_signal_emitted(samurai, "defeated", "4 HP gone in one 2-damage slash")
	assert_has(_numbers(), "4!!", "a gold sneak number")


func test_an_aware_samurai_takes_normal_damage() -> void:
	var samurai := _samurai(0.0)
	await _stand_at(-200.0)
	await wait_physics_frames(3)
	await _stand_at(40.0)
	await _face_left()
	await _tap(&"slash")
	await wait_physics_frames(3)
	assert_eq(samurai.health.hp, 2)
	assert_has(_numbers(), "2")


func test_a_shuriken_from_behind_is_never_doubled_but_alerts_him() -> void:
	var samurai := _samurai(0.0)
	await _stand_at(160.0)
	await _face_left()
	await _tap(&"throw")
	await wait_seconds(0.4)
	assert_eq(samurai.health.hp, 3)
	assert_true(samurai.brain.aware)
	assert_false(samurai.get_node("Sprite").flip_h, "turned to face where it came from")


func test_a_sneak_attack_he_survives_alerts_him() -> void:
	var samurai := _samurai(0.0, 10)
	await _stand_at(40.0)
	await _face_left()
	await _tap(&"slash")
	await wait_physics_frames(3)
	assert_eq(samurai.health.hp, 6, "doubled")
	assert_true(samurai.brain.aware)
	assert_false(samurai.get_node("Sprite").flip_h, "turned to face him")


func test_an_air_spin_dropping_in_from_above_is_a_sneak_attack() -> void:
	var samurai := _samurai(0.0)
	player.respawn_at(Vector2(-20.0, FLOOR_Y - 140.0))  # in the air ahead of him, never having stood on his floor
	for i in 120:
		await wait_physics_frames(1)
		if player.global_position.y > FLOOR_Y - 90.0:
			break
	assert_false(samurai.brain.aware, "dropping in unseen")
	await _tap(&"slash")
	await wait_physics_frames(3)
	assert_signal_emitted(samurai, "defeated")


func test_a_perched_rope_ninja_takes_a_sneak_attack() -> void:
	var ninja: RopeNinja = NinjaScene.instantiate()
	var rope := (ninja.tuning as RopeNinjaTuning).rope_length
	ninja.position = Vector2(-600.0, FLOOR_Y - 16.0 - rope)
	add_child_autofree(ninja)
	watch_signals(ninja)
	await wait_physics_frames(2)
	assert_true(ninja.is_unaware(), "unaware while perched")
	player.respawn_at(ninja.global_position + Vector2(20.0, -120.0))  # dropping in behind his perch
	for i in 120:
		await wait_physics_frames(1)
		if player.global_position.y > ninja.global_position.y - 30.0:
			break
	await _tap(&"slash")
	await wait_physics_frames(3)
	assert_signal_emitted(ninja, "defeated", "4 HP gone in one doubled spin")


func test_a_rope_ninja_already_swinging_is_aware() -> void:
	var ninja: RopeNinja = NinjaScene.instantiate()
	var rope := (ninja.tuning as RopeNinjaTuning).rope_length
	ninja.position = Vector2(0.0, FLOOR_Y - 16.0 - rope)
	add_child_autofree(ninja)
	await _stand_at(-150.0)
	await wait_physics_frames(3)
	assert_false(ninja.is_unaware())


func test_a_shuriken_alerts_a_perched_rope_ninja() -> void:
	var ninja: RopeNinja = NinjaScene.instantiate()
	var rope := (ninja.tuning as RopeNinjaTuning).rope_length
	ninja.position = Vector2(-900.0, FLOOR_Y - 16.0 - rope)
	add_child_autofree(ninja)
	await wait_physics_frames(2)
	ninja.take_hit(1, 1.0)
	await wait_physics_frames(1)
	assert_eq(ninja.brain_state(), RopeNinjaBrain.State.WINDUP)


func test_training_dummies_never_take_sneak_attacks() -> void:
	var dummy: TrainingDummy = DummyScene.instantiate()
	dummy.position = Vector2(560.0, FLOOR_Y)
	add_child_autofree(dummy)
	await _stand_at(600.0)
	await _face_left()
	await _tap(&"slash")
	await wait_physics_frames(3)
	assert_eq(dummy.hp, dummy.max_hp - 2)
