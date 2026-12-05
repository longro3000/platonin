# ABOUTME: Integration tests for the air spin slash: pressing slash in the air spins the katana around Hopmaru,
# ABOUTME: hitting both sides; 1 spin right away, a 2nd after 0.4s airborne, never more; landing gives a fresh one.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const DummyScene := preload("res://scenes/training_dummy.tscn")
const CrateScene := preload("res://scenes/crate.tscn")

var player: Player
var spins := 0


func after_each() -> void:
	for action in ["move_left", "move_right", "jump", "slash"]:
		Input.action_release(action)
	for group in ["damage_numbers", "hit_sparks", "shurikens"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()


## A player in free fall (no floor below), so he stays airborne for the whole test.
func _spawn_falling() -> void:
	_spawn(Vector2(0, -2000))
	await wait_physics_frames(2)


func _spawn(at: Vector2) -> void:
	spins = 0
	player = PlayerScene.instantiate()
	player.position = at
	add_child_autofree(player)
	player.spin_slashed.connect(func() -> void: spins += 1)


func _floor() -> void:
	var platform: Platform = PlatformScene.instantiate()
	platform.size = Vector2(4000, 40)
	platform.position = Vector2(0, 200)
	add_child_autofree(platform)


## A training dummy placed beside the player right now, dx to the left (-) or right (+).
func _dummy_beside(dx: float) -> TrainingDummy:
	var dummy: TrainingDummy = DummyScene.instantiate()
	dummy.position = player.position + Vector2(dx, 0)
	add_child_autofree(dummy)
	return dummy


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


func _press_slash_at_airtime(seconds: float, start_msec: int) -> void:
	var wait := seconds - (Time.get_ticks_msec() - start_msec) / 1000.0
	if wait > 0.0:
		await wait_seconds(wait)
	await _tap(&"slash")


func test_slash_in_the_air_spins() -> void:
	await _spawn_falling()
	await _tap(&"slash")
	await wait_physics_frames(1)
	assert_eq(spins, 1)
	assert_eq(player.get_node("Sprite").animation, &"spin")
	assert_true(player.get_node("SpinArc").visible)
	assert_false(player.get_node("AttackPivot/SlashArc").visible, "no forward arc during a spin")


func test_spin_hits_targets_on_both_sides() -> void:
	await _spawn_falling()
	var left := _dummy_beside(-34.0)
	var right := _dummy_beside(34.0)
	await _tap(&"slash")
	await wait_physics_frames(3)
	assert_eq(left.hits_taken, 1, "behind")
	assert_eq(right.hits_taken, 1, "in front")


func test_spin_hits_each_target_once() -> void:
	await _spawn_falling()
	var right := _dummy_beside(30.0)
	await _tap(&"slash")
	await wait_seconds(player.combat.spin_active_time + 0.05)
	assert_eq(right.hits_taken, 1)


func test_spin_does_spin_damage() -> void:
	await _spawn_falling()
	var crate: Breakable = CrateScene.instantiate()
	crate.position = player.position + Vector2(-30, 16)
	add_child_autofree(crate)
	await _tap(&"slash")
	await wait_physics_frames(3)
	assert_eq(crate.health.hp, crate.health.max_hp - player.combat.spin_damage, "the crate behind him is hit")


func test_slash_on_the_ground_stays_a_forward_slash() -> void:
	_floor()
	_spawn(Vector2(0, 168))
	await wait_physics_frames(20)
	var left := _dummy_beside(-34.0)
	var right := _dummy_beside(34.0)
	await _tap(&"slash")
	await wait_physics_frames(3)
	assert_eq(spins, 0)
	assert_eq(right.hits_taken, 1)
	assert_eq(left.hits_taken, 0)


func test_short_airtime_allows_one_spin() -> void:
	await _spawn_falling()
	var start := Time.get_ticks_msec()
	await _press_slash_at_airtime(0.03, start)
	await _press_slash_at_airtime(0.34, start)  # katana ready again, but under 0.4s airborne
	await wait_physics_frames(2)
	assert_eq(spins, 1)


func test_longer_airtime_allows_a_second_spin_but_no_third() -> void:
	await _spawn_falling()
	var start := Time.get_ticks_msec()
	await _press_slash_at_airtime(0.03, start)
	await _press_slash_at_airtime(0.5, start)
	await _press_slash_at_airtime(0.9, start)
	await _press_slash_at_airtime(1.3, start)
	await wait_physics_frames(2)
	assert_eq(spins, 2)


func test_landing_gives_a_fresh_spin() -> void:
	_floor()
	_spawn(Vector2(0, 168))
	await wait_physics_frames(20)
	for jump in 2:
		Input.action_press(&"jump")
		await wait_physics_frames(4)
		await _tap(&"slash")
		Input.action_release(&"jump")
		await wait_seconds(1.0)
		assert_true(player.is_on_floor(), "landed")
	assert_eq(spins, 2)
