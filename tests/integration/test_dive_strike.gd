# ABOUTME: Integration tests for the dive strike, the skill learned from Tsukikage: once known, Down + C in the air plunges
# ABOUTME: straight down striking what it meets, then bursts on landing; before that (and on the ground) C is unchanged.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const DummyScene := preload("res://scenes/training_dummy.tscn")
const CrateScene := preload("res://scenes/crate.tscn")

## The floor's top edge, and where Hopmaru stands on it.
const FLOOR_Y := 400.0
const STAND_Y := 384.0
const ACTIONS := ["move_left", "move_right", "move_down", "jump", "slash", "dash"]

var player: Player


func after_each() -> void:
	for action in ACTIONS:
		Input.action_release(action)
	for group in ["damage_numbers", "hit_sparks", "dash_shadows"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()


func _floor(left: float = -600.0, right: float = 600.0) -> Platform:
	var platform: Platform = PlatformScene.instantiate()
	platform.size = Vector2(right - left, 40)
	platform.position = Vector2((left + right) / 2.0, FLOOR_Y + 20)
	add_child_autofree(platform)
	return platform


## Hopmaru hanging in the air `height` above the floor (falling from rest), knowing the dive strike or not.
func _spawn_in_air(height: float, knows_dive: bool = true) -> void:
	player = PlayerScene.instantiate()
	player.position = Vector2(0, STAND_Y - height)
	add_child_autofree(player)
	if knows_dive:
		player.learn_skill(&"dive_strike")
	await wait_physics_frames(1)


func _send(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


## Holds Down and taps C.
func _dive() -> void:
	_send(&"move_down", true)
	_send(&"slash", true)
	await wait_physics_frames(1)
	_send(&"slash", false)
	await wait_physics_frames(1)
	_send(&"move_down", false)


func _dummy(x: float, y: float = STAND_Y - 12, hp: int = 20) -> TrainingDummy:
	var dummy: TrainingDummy = DummyScene.instantiate()
	dummy.max_hp = hp
	dummy.position = Vector2(x, y)
	add_child_autofree(dummy)
	return dummy


func _wait_until_landed(seconds: float = 2.0) -> void:
	var t := 0.0
	while not player.is_on_floor() and t < seconds:
		await wait_physics_frames(1)
		t += 1.0 / 60.0


func test_down_is_its_own_action_on_down_and_s() -> void:
	assert_true(InputMap.has_action(&"move_down"))
	var keys := InputMap.action_get_events(&"move_down").filter(func(e: InputEvent) -> bool: return e is InputEventKey).map(func(e: InputEvent) -> Key: return (e as InputEventKey).physical_keycode)
	assert_has(keys, KEY_DOWN)
	assert_has(keys, KEY_S)


func test_before_it_is_learned_down_and_c_in_the_air_spins() -> void:
	_floor()
	await _spawn_in_air(240.0, false)
	watch_signals(player)
	await _dive()
	assert_signal_emitted(player, "spin_slashed")
	assert_signal_not_emitted(player, "dive_struck")
	assert_lt(player.velocity.y, player.combat.dive_strike_speed)


func test_c_in_the_air_without_down_still_spins() -> void:
	_floor()
	await _spawn_in_air(240.0)
	watch_signals(player)
	_send(&"slash", true)
	await wait_physics_frames(1)
	_send(&"slash", false)
	assert_signal_emitted(player, "spin_slashed")
	assert_signal_not_emitted(player, "dive_struck")


func test_down_and_c_on_the_ground_is_a_plain_slash() -> void:
	_floor()
	await _spawn_in_air(0.0)
	await wait_physics_frames(4)
	watch_signals(player)
	await _dive()
	assert_signal_not_emitted(player, "dive_struck")
	assert_eq(player.get_node("Sprite").animation, &"slash")


func test_the_plunge_goes_straight_down_fast_whatever_he_presses() -> void:
	_floor()
	await _spawn_in_air(300.0)
	watch_signals(player)
	_send(&"move_right", true)
	await _dive()
	await wait_physics_frames(2)
	assert_signal_emitted(player, "dive_struck")
	assert_eq(player.velocity, Vector2(0, player.combat.dive_strike_speed))
	assert_eq(player.get_node("Sprite").animation, &"dive_strike")
	var x := player.global_position.x
	await wait_physics_frames(3)
	assert_almost_eq(player.global_position.x, x, 0.01, "no drifting sideways")


func test_the_plunge_ends_on_landing_with_a_shake_and_control_back() -> void:
	_floor()
	await _spawn_in_air(300.0)
	watch_signals(player)
	await _dive()
	await _wait_until_landed()
	await wait_physics_frames(1)
	assert_signal_emitted(player, "dive_landed")
	assert_almost_eq(player.global_position.y, STAND_Y, 1.0)
	_send(&"move_right", true)
	await wait_seconds(0.3)
	assert_gt(player.global_position.x, 10.0, "he walks again")


func test_the_plunge_strikes_a_foe_it_falls_through() -> void:
	_floor()
	await _spawn_in_air(300.0)
	var dummy := _dummy(0.0, STAND_Y - 150.0)
	await _dive()
	await _wait_until_landed()
	assert_eq(dummy.hp, dummy.max_hp - player.combat.dive_strike_damage, "struck once, for full damage")


func test_the_landing_burst_hits_foes_beside_him_but_not_far_ones() -> void:
	_floor()
	await _spawn_in_air(300.0)
	var near := _dummy(40.0)
	var far := _dummy(120.0)
	await _dive()
	await _wait_until_landed()
	await wait_physics_frames(2)
	assert_eq(near.hp, near.max_hp - player.combat.dive_burst_damage)
	assert_eq(far.hp, far.max_hp)


func test_a_foe_struck_on_the_way_down_is_not_burst_again() -> void:
	_floor()
	await _spawn_in_air(300.0)
	var dummy := _dummy(0.0)
	await _dive()
	await _wait_until_landed()
	await wait_physics_frames(2)
	assert_eq(dummy.hp, dummy.max_hp - player.combat.dive_strike_damage)


func test_the_plunge_smashes_a_crate_below() -> void:
	_floor()
	await _spawn_in_air(300.0)
	var crate: Breakable = CrateScene.instantiate()
	crate.position = Vector2(0, FLOOR_Y - 16)
	add_child_autofree(crate)
	await _dive()
	await wait_seconds(1.0)
	assert_true(not is_instance_valid(crate) or crate.is_broken(), "smashed (and cleared away)")
	assert_almost_eq(player.global_position.y, STAND_Y, 1.0, "and lands on the floor beneath it")
