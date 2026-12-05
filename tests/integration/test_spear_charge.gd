# ABOUTME: Integration tests for the spear charge, the skill learned from the Gate Warden: once known, Z then C on the
# ABOUTME: ground starts a fresh dash running the spear through every target in its way; before that, no dash combo.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const DummyScene := preload("res://scenes/training_dummy.tscn")
const SamuraiScene := preload("res://scenes/samurai.tscn")
const CrateScene := preload("res://scenes/crate.tscn")

const STAND_Y := 164.0
const ACTIONS := ["move_left", "move_right", "jump", "slash", "dash"]

var player: Player


func after_each() -> void:
	for action in ACTIONS:
		Input.action_release(action)
	for group in ["damage_numbers", "hit_sparks", "shurikens", "dash_shadows"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()


## A floor whose top edge is at y=180, spanning left..right.
func _floor(left: float, right: float) -> Platform:
	var platform: Platform = PlatformScene.instantiate()
	platform.size = Vector2(right - left, 40)
	platform.position = Vector2((left + right) / 2.0, 200)
	add_child_autofree(platform)
	return platform


func _spawn(knows_spear: bool = true, x: float = 0.0) -> void:
	player = PlayerScene.instantiate()
	player.position = Vector2(x, STAND_Y)
	add_child_autofree(player)
	if knows_spear:
		player.learn_skill(&"spear_charge")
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


func _spear_charge() -> void:
	await _tap(&"dash")
	await _tap(&"slash")


func _dummy(x: float, hp: int = 10) -> TrainingDummy:
	var dummy: TrainingDummy = DummyScene.instantiate()
	dummy.max_hp = hp
	dummy.position = Vector2(x, STAND_Y - 12)
	add_child_autofree(dummy)
	return dummy


func test_it_is_unknown_until_learned() -> void:
	_floor(-400, 2000)
	await _spawn(false)
	assert_false(player.knows_skill(&"spear_charge"))
	player.learn_skill(&"spear_charge")
	assert_true(player.knows_skill(&"spear_charge"))


func test_without_the_skill_z_then_c_on_the_ground_is_a_plain_slash() -> void:
	_floor(-400, 2000)
	await _spawn(false)
	watch_signals(player)
	await _spear_charge()
	assert_signal_not_emitted(player, "dash_slashed", "no combo before the Gate Warden is beaten")
	assert_signal_not_emitted(player, "spear_charged")
	assert_true(player.get_node("AttackPivot/SlashArc").visible)
	assert_false(player.get_node("AttackPivot/DashSlashArc").visible)


func test_without_the_skill_z_then_c_in_the_air_is_a_spin() -> void:
	_floor(-400, 2000)
	await _spawn(false)
	watch_signals(player)
	_send(&"jump", true)
	await wait_physics_frames(6)
	await _spear_charge()
	_send(&"jump", false)
	assert_signal_not_emitted(player, "dash_slashed", "no combo before the Gate Warden is beaten")
	assert_signal_emitted(player, "spin_slashed")


func test_with_the_skill_z_then_c_on_the_ground_is_a_spear_charge() -> void:
	_floor(-400, 2000)
	await _spawn()
	watch_signals(player)
	await _spear_charge()
	assert_signal_emitted(player, "spear_charged")
	assert_signal_not_emitted(player, "dash_slashed")
	assert_eq(player.get_node("Sprite").animation, &"spear_charge")
	assert_true(player.get_node("AttackPivot/SpearThrust").visible)
	assert_false(player.get_node("AttackPivot/DashSlashArc").visible)
	await wait_seconds(0.5)
	assert_false(player.get_node("AttackPivot/SpearThrust").visible, "the spear is put away after the charge")


func test_in_the_air_z_then_c_stays_a_dash_slash() -> void:
	_floor(-400, 2000)
	await _spawn()
	watch_signals(player)
	_send(&"jump", true)
	await wait_physics_frames(6)
	await _spear_charge()
	_send(&"jump", false)
	assert_signal_emitted(player, "dash_slashed")
	assert_signal_not_emitted(player, "spear_charged")


## How far Hopmaru gets from the frame `action` is tapped until his dash ends.
func _run_from_tap(action: StringName) -> float:
	var from := player.global_position.x
	await _tap(action)
	while player.is_dashing():
		await wait_physics_frames(1)
	return player.global_position.x - from


func test_the_charge_runs_a_whole_dash_from_the_press() -> void:
	_floor(-400, 2000)
	await _spawn()
	var plain_dash := await _run_from_tap(&"dash")
	await wait_seconds(0.8)
	await _tap(&"dash")
	await wait_physics_frames(6)
	var charge := await _run_from_tap(&"slash")
	assert_almost_eq(charge, plain_dash, 8.0, "as far as a fresh dash, counted from the press")


func test_it_pierces_every_target_in_its_way_once_each() -> void:
	_floor(-400, 2000)
	await _spawn()
	var dummies := [_dummy(50.0), _dummy(80.0), _dummy(110.0)]
	await _spear_charge()
	await wait_seconds(0.5)
	var combat: CombatTuning = player.combat
	for dummy: TrainingDummy in dummies:
		assert_eq(dummy.hits_taken, 1, "struck once")
		assert_eq(dummy.hp, 10 - combat.spear_charge_damage)


func test_it_never_hits_behind() -> void:
	_floor(-400, 2000)
	await _spawn()
	var behind := _dummy(-40.0)
	await _spear_charge()
	await wait_seconds(0.5)
	assert_eq(behind.hits_taken, 0)


func test_it_runs_through_a_samurai_and_tosses_it_back_behind_him() -> void:
	_floor(-400, 2000)
	await _spawn()
	var samurai: Enemy = SamuraiScene.instantiate()
	samurai.position = Vector2(70, STAND_Y)
	add_child_autofree(samurai)
	await wait_physics_frames(2)
	var hp := player.health.hp
	await _spear_charge()
	await wait_seconds(0.4)
	var combat: CombatTuning = player.combat
	assert_eq(samurai.health.hp, samurai.health.max_hp - combat.spear_charge_damage)
	assert_gt(player.global_position.x, samurai.global_position.x, "came out on the far side")
	assert_lt(samurai.global_position.x, 70.0 - combat.spear_charge_shove * 0.5, "tossed back the way he came")
	assert_eq(player.health.hp, hp, "running through it costs nothing")


func test_nothing_hurts_him_during_the_charge() -> void:
	_floor(-400, 2000)
	await _spawn()
	await _tap(&"dash")
	await _tap(&"slash")
	var hp := player.health.hp
	player.take_hit(1, -1.0)
	assert_eq(player.health.hp, hp)
	while player.is_dashing():
		await wait_physics_frames(1)
	await wait_physics_frames(2)
	player.take_hit(1, -1.0)
	assert_eq(player.health.hp, hp - 1, "hurt again once the charge is over")


func test_a_toss_never_throws_a_foe_off_its_floor() -> void:
	_floor(0, 2000)
	await _spawn(true, 24.0)
	var samurai: Enemy = SamuraiScene.instantiate()
	samurai.position = Vector2(64, STAND_Y)
	add_child_autofree(samurai)
	await wait_physics_frames(2)
	await _spear_charge()
	await wait_seconds(0.4)
	assert_gte(samurai.global_position.x, 16.0 - 1.0, "stops at the ledge")
	assert_almost_eq(samurai.global_position.y, STAND_Y, 0.5)


func test_it_smashes_a_crate_in_its_way() -> void:
	_floor(-400, 2000)
	await _spawn()
	var crate: Breakable = CrateScene.instantiate()
	crate.position = Vector2(80, STAND_Y)
	add_child_autofree(crate)
	await _spear_charge()
	await wait_seconds(0.5)
	assert_true(not is_instance_valid(crate) or crate.is_broken(), "smashed (and cleared away)")
