# ABOUTME: Integration tests for the rope ninja: perched high on a rope from the canopy, he swings down at Hopmaru once he
# ABOUTME: comes near, a dash slips through the swing, and he hangs dazed (harmless) at the bottom where slashes beat him.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const NinjaScene := preload("res://scenes/rope_ninja.tscn")
const FLOOR_Y := 400.0

var player: Player
var ninja: RopeNinja


func before_each() -> void:
	var ground: Platform = PlatformScene.instantiate()
	ground.size = Vector2(3000, 40)
	ground.position = Vector2(0, FLOOR_Y + 20.0)
	add_child_autofree(ground)
	player = PlayerScene.instantiate()
	player.position = Vector2(-600, FLOOR_Y - 16.0)
	add_child_autofree(player)
	ninja = NinjaScene.instantiate()
	ninja.position = _anchor()
	add_child_autofree(ninja)
	watch_signals(ninja)
	await wait_physics_frames(4)


func after_each() -> void:
	for action in ["move_left", "move_right", "jump", "slash", "dash"]:
		Input.action_release(action)
	for group in ["damage_numbers", "hit_sparks", "dash_shadows"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()


## Where the rope hangs from: the bottom of the swing is at Hopmaru's height.
func _anchor() -> Vector2:
	var tuning: RopeNinjaTuning = load("res://resources/rope_ninja_tuning.tres")
	return Vector2(0, FLOOR_Y - 16.0 - tuning.rope_length)


func _tuning() -> RopeNinjaTuning:
	return ninja.tuning as RopeNinjaTuning


func _stand_at(x: float) -> void:
	player.respawn_at(Vector2(x, FLOOR_Y - 16.0))
	await wait_physics_frames(2)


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


func _wait_for(state: RopeNinjaBrain.State, max_seconds: float = 4.0) -> void:
	var t := 0.0
	while ninja.brain_state() != state and t < max_seconds:
		await wait_physics_frames(1)
		t += 1.0 / 60.0


func test_he_waits_perched_high_beside_his_anchor() -> void:
	assert_eq(ninja.brain_state(), RopeNinjaBrain.State.PERCHED)
	assert_eq(ninja.anchor(), _anchor())
	assert_gt(ninja.global_position.x, _anchor().x + 100.0, "out to the side")
	assert_lt(ninja.global_position.y, FLOOR_Y - 100.0, "well above Hopmaru's head")


func test_coming_near_sets_off_a_telegraphed_wind_up() -> void:
	await _stand_at(-150.0)
	await wait_physics_frames(3)
	assert_eq(ninja.brain_state(), RopeNinjaBrain.State.WINDUP)
	assert_true(ninja.get_node("Alert").visible)
	assert_eq(player.health.hp, player.health.max_hp, "the wind-up itself is harmless")


func test_the_swing_hits_hopmaru_standing_under_it() -> void:
	await _stand_at(0.0)
	await _wait_for(RopeNinjaBrain.State.HANG)
	assert_lt(player.health.hp, player.health.max_hp)


func test_a_dash_slips_through_the_swing() -> void:
	await _stand_at(-60.0)
	await _wait_for(RopeNinjaBrain.State.SWING)
	# He reaches the bottom half a pass in; dash right through him as he gets there.
	await wait_seconds(_tuning().swing_time / 2.0 - 0.15)
	await _tap(&"dash")
	await wait_seconds(0.3)
	assert_eq(player.health.hp, player.health.max_hp)


func test_hanging_dazed_he_is_harmless_and_slashes_beat_him() -> void:
	await _stand_at(-400.0)
	await _stand_at(-200.0)  # sets him off from outside the swing's reach
	await _wait_for(RopeNinjaBrain.State.HANG)
	assert_eq(player.health.hp, player.health.max_hp, "the swing never reached him out here")
	assert_almost_eq(ninja.global_position.x, _anchor().x, 1.0, "hanging at the bottom")
	await _stand_at(-36.0)
	assert_eq(player.health.hp, player.health.max_hp, "standing beside him while he hangs is safe")
	await _tap(&"slash")
	await wait_seconds(0.4)
	await _tap(&"slash")
	await wait_seconds(0.1)
	assert_signal_emitted(ninja, "defeated")


func test_after_hanging_he_climbs_back_to_his_perch() -> void:
	await _stand_at(-200.0)
	await _wait_for(RopeNinjaBrain.State.CLIMB)
	await _wait_for(RopeNinjaBrain.State.REST)
	assert_gt(ninja.global_position.x, _anchor().x + 100.0, "back on the perch")


func test_defeated_he_drops_off_the_rope_and_fades() -> void:
	ninja.take_hit(ninja.health.max_hp, 1.0)
	var was := ninja.global_position.y
	await wait_seconds(0.3)
	assert_gt(ninja.global_position.y, was + 10.0, "falls")
	await wait_seconds(0.6)
	assert_false(is_instance_valid(ninja), "gone")
