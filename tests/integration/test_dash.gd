# ABOUTME: Integration tests for dashing with real physics: Z dashes along the ground or once in the air, a dash jump
# ABOUTME: clears a pit a running jump can't, and once learned, slashing mid air dash strikes twice straight ahead.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const DummyScene := preload("res://scenes/training_dummy.tscn")
## Feet height for the player standing on a floor whose top is at y=180.
const STAND_Y := 164.0
const ACTIONS := ["move_left", "move_right", "jump", "slash", "dash"]

var player: Player


func after_each() -> void:
	for action in ACTIONS:
		Input.action_release(action)
	for group in ["damage_numbers", "hit_sparks", "shurikens"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()


## A floor whose top edge is at y=180, spanning left..right.
func _floor(left: float, right: float) -> Platform:
	var platform: Platform = PlatformScene.instantiate()
	platform.size = Vector2(right - left, 40)
	platform.position = Vector2((left + right) / 2.0, 200)
	add_child_autofree(platform)
	return platform


func _spawn(x: float, y: float = STAND_Y) -> void:
	player = PlayerScene.instantiate()
	player.position = Vector2(x, y)
	add_child_autofree(player)
	await wait_physics_frames(4)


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


## The dash slash comes with the spear charge (learned from the Gate Warden) and is Z then C in the air: teaches it,
## jumps, then dashes and slashes.
func _air_dash_slash() -> void:
	player.learn_skill(&"spear_charge")
	_send(&"jump", true)
	await wait_seconds(0.13)  # just past the dash jump window, so the dash is an air dash, still low enough to hit
	await _tap(&"dash")
	await _tap(&"slash")
	_send(&"jump", false)


## Runs right to full speed, then from x_take_off jumps (dashing first when asked) holding right, and returns
## the floor the player ends up on (null if he fell in the pit).
func _run_and_jump(x_take_off: float, dash: bool) -> Node:
	_send(&"move_right", true)
	while player.global_position.x < x_take_off:
		await wait_physics_frames(1)
	if dash:
		await _tap(&"dash")
	_send(&"jump", true)
	await wait_seconds(1.2)
	_send(&"jump", false)
	_send(&"move_right", false)
	return player.standing_on() if player.global_position.y < 200.0 else null


func test_dash_key_is_z() -> void:
	var keys := InputMap.action_get_events(&"dash").filter(func(e: InputEvent) -> bool: return e is InputEventKey).map(func(e: InputEvent) -> int: return e.physical_keycode)
	assert_has(keys, KEY_Z)


func test_ground_dash_covers_more_ground_than_running() -> void:
	_floor(-200, 2000)
	await _spawn(0.0)
	_send(&"move_right", true)
	await wait_seconds(0.25)
	var run_start := player.global_position.x
	await wait_seconds(0.25)
	var run_distance := player.global_position.x - run_start
	var dash_start := player.global_position.x
	await _tap(&"dash")
	await wait_seconds(0.24)
	assert_gt(player.global_position.x - dash_start, run_distance + 20.0)
	assert_true(player.is_on_floor())


func test_dash_goes_the_way_he_faces_without_steering() -> void:
	_floor(-400, 400)
	await _spawn(0.0)
	await _tap(&"move_left")
	await wait_physics_frames(10)
	var start := player.global_position.x
	await _tap(&"dash")
	await wait_seconds(0.2)
	assert_lt(player.global_position.x, start - 50.0)


func test_running_jump_falls_short_of_a_wide_pit() -> void:
	_floor(-400, 300)
	var far := _floor(440, 1200)  # 140px pit, as wide as the chapter's widest
	await _spawn(0.0)
	assert_ne(await _run_and_jump(270.0, false), far)


func test_dash_jump_clears_a_pit_wider_than_any_in_the_chapter() -> void:
	_floor(-400, 300)
	var far := _floor(500, 1200)  # 200px pit
	await _spawn(0.0)
	assert_eq(await _run_and_jump(250.0, true), far)


func test_a_jump_then_a_quick_dash_is_a_dash_jump_over_the_wide_pit() -> void:
	_floor(-400, 300)
	var far := _floor(500, 1200)  # 200px pit
	await _spawn(0.0)
	watch_signals(player)
	_send(&"move_right", true)
	while player.global_position.x < 250.0:
		await wait_physics_frames(1)
	_send(&"jump", true)
	await wait_physics_frames(1)
	await _tap(&"dash")
	assert_signal_emitted(player, "dashed", "it counts as a dash")
	await wait_seconds(1.2)
	_send(&"jump", false)
	_send(&"move_right", false)
	assert_eq(player.standing_on() if player.global_position.y < 200.0 else null, far)


func test_a_jump_late_in_a_dash_is_a_plain_jump_that_falls_short() -> void:
	_floor(-400, 300)
	var far := _floor(500, 1200)  # 200px pit
	await _spawn(0.0)
	_send(&"move_right", true)
	while player.global_position.x < 150.0:
		await wait_physics_frames(1)
	await _tap(&"dash")
	await wait_seconds(0.17)  # well past the dash jump window, still dashing
	assert_true(player.is_dashing())
	_send(&"jump", true)
	await wait_seconds(1.2)
	_send(&"jump", false)
	_send(&"move_right", false)
	assert_ne(player.standing_on() if player.global_position.y < 200.0 else null, far)


func test_air_dash_flies_level_once_per_jump() -> void:
	_floor(-400, 2000)
	await _spawn(0.0)
	await _tap(&"jump")
	await wait_physics_frames(12)
	await _tap(&"dash")
	var y := player.global_position.y
	var x := player.global_position.x
	await wait_physics_frames(8)
	assert_almost_eq(player.global_position.y, y, 2.0, "flies level")
	assert_gt(player.global_position.x, x + 40.0, "flies forward")
	await wait_physics_frames(10)
	var x_after := player.global_position.x
	await _tap(&"dash")
	await wait_physics_frames(6)
	assert_lt(player.global_position.x - x_after, 30.0, "no second air dash")


func test_dash_shows_the_dash_animation() -> void:
	_floor(-400, 2000)
	await _spawn(0.0)
	await _tap(&"dash")
	assert_eq(player.get_node("Sprite").animation, &"dash")


func test_dash_slash_strikes_a_target_ahead_twice() -> void:
	_floor(-400, 2000)
	await _spawn(0.0)
	var dummy: TrainingDummy = DummyScene.instantiate()
	dummy.position = Vector2(120, STAND_Y - 64)  # level with the air dash, which comes past the dash jump window
	add_child_autofree(dummy)
	var dash_slashes := [0]
	player.dash_slashed.connect(func() -> void: dash_slashes[0] += 1)
	await _air_dash_slash()
	await wait_seconds(0.5)
	assert_eq(dash_slashes[0], 1)
	assert_eq(dummy.hits_taken, 2, "two strikes from one dash slash")


func test_dash_slash_has_its_own_pose_and_effect() -> void:
	_floor(-400, 2000)
	await _spawn(0.0)
	await _air_dash_slash()
	assert_eq(player.get_node("Sprite").animation, &"dash_slash")
	assert_true(player.get_node("AttackPivot/DashSlashArc").visible)
	assert_false(player.get_node("AttackPivot/SlashArc").visible, "not the plain slash arc")


func test_dash_slash_never_hits_behind() -> void:
	_floor(-400, 2000)
	await _spawn(0.0)
	var behind: TrainingDummy = DummyScene.instantiate()
	behind.position = Vector2(-40, STAND_Y - 12)
	add_child_autofree(behind)
	await _air_dash_slash()
	await wait_seconds(0.5)
	assert_eq(behind.hits_taken, 0)


func test_slash_without_a_dash_still_hits_once() -> void:
	_floor(-400, 2000)
	await _spawn(0.0)
	var dummy: TrainingDummy = DummyScene.instantiate()
	dummy.position = Vector2(36, STAND_Y - 12)
	add_child_autofree(dummy)
	await _tap(&"slash")
	await wait_seconds(0.5)
	assert_eq(dummy.hits_taken, 1)
