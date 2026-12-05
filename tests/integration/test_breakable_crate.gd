# ABOUTME: Integration tests for breakable crates: katana and shuriken crack then smash them, arrows do not,
# ABOUTME: and a smashed crate stops blocking movement and sight. Barrels stay unbreakable.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const CrateScene := preload("res://scenes/crate.tscn")
const BarrelScene := preload("res://scenes/barrel.tscn")
const ArcherScene := preload("res://scenes/archer.tscn")
const ArrowScene := preload("res://scenes/arrow.tscn")
const STAND_Y := 164.0
const CRACKED := preload("res://assets/props/crate_cracked.png")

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


func _crate(x: float) -> Breakable:
	var crate: Breakable = CrateScene.instantiate()
	crate.position = Vector2(x, 180)
	add_child_autofree(crate)
	watch_signals(crate)
	return crate


func _tap(action: StringName) -> void:
	var down := InputEventAction.new()
	down.action = action
	down.pressed = true
	Input.parse_input_event(down)
	Input.flush_buffered_events()
	await wait_physics_frames(2)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()


func _hold(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func test_crate_takes_three_damage() -> void:
	var crate := _crate(40.0)
	assert_eq(crate.health.max_hp, 3)


func test_one_slash_cracks_the_crate() -> void:
	var crate := _crate(40.0)
	await _tap(&"slash")
	await wait_physics_frames(3)
	assert_eq(crate.health.hp, 1)
	assert_eq(crate.get_node("Sprite2D").texture, CRACKED)
	assert_false(crate.is_broken())


func test_two_slashes_smash_the_crate() -> void:
	var crate := _crate(40.0)
	await _tap(&"slash")
	await wait_seconds(0.4)
	await _tap(&"slash")
	await wait_physics_frames(3)
	assert_signal_emitted(crate, "broken")
	assert_true(crate.is_broken())
	assert_gt(get_tree().get_nodes_in_group("hit_sparks").size(), 0, "splinters fly")
	await wait_seconds(0.5)
	assert_false(is_instance_valid(crate), "smashed crate is removed")


func test_shurikens_chip_away_and_stop_at_the_crate() -> void:
	var crate := _crate(150.0)
	var smashed := [false]  # the crate frees itself shortly after breaking, so record the signal here
	crate.broken.connect(func() -> void: smashed[0] = true)
	for i in 3:
		await _tap(&"throw")
		await wait_seconds(0.45)
	assert_true(smashed[0])


func test_shuriken_hit_does_not_fly_through() -> void:
	var crate := _crate(150.0)
	await _tap(&"throw")
	await wait_seconds(0.2)
	assert_eq(crate.health.hp, 2)
	assert_eq(get_tree().get_nodes_in_group("shurikens").size(), 0)


func test_arrows_do_not_break_crates() -> void:
	var crate := _crate(150.0)
	var arrow: Projectile = ArrowScene.instantiate()
	arrow.launch(-1.0, 420.0, 400.0, 1)
	arrow.position = Vector2(300, 162)
	add_child_autofree(arrow)
	await wait_seconds(0.6)
	assert_eq(crate.health.hp, crate.health.max_hp)


func test_smashed_crate_stops_blocking_the_way() -> void:
	var crate := _crate(40.0)
	crate.take_hit(3, 1.0)
	await wait_physics_frames(2)
	_hold(&"move_right", true)
	await wait_seconds(0.5)
	assert_gt(player.position.x, 80.0)


func test_smashed_crate_stops_hiding_the_player() -> void:
	var crate := _crate(150.0)
	var archer: Enemy = ArcherScene.instantiate()
	archer.position = Vector2(300, STAND_Y)
	add_child_autofree(archer)
	await wait_seconds(0.5)
	assert_eq(archer.brain.state, EnemyBrain.State.IDLE, "hidden behind the crate")
	crate.take_hit(3, 1.0)
	await wait_seconds(0.3)
	assert_ne(archer.brain.state, EnemyBrain.State.IDLE, "seen once the crate is gone")


func test_smashed_crate_is_no_longer_cover() -> void:
	var crate := _crate(40.0)
	crate.take_hit(3, 1.0)
	assert_false(crate.is_in_group("cover"))


func test_barrels_are_unbreakable() -> void:
	var barrel: StaticBody2D = BarrelScene.instantiate()
	barrel.position = Vector2(40, 180)
	add_child_autofree(barrel)
	await _tap(&"slash")
	await wait_seconds(0.4)
	await _tap(&"slash")
	await wait_seconds(0.5)
	assert_true(is_instance_valid(barrel))
	assert_false(barrel.has_method("take_hit"))
