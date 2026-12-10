# ABOUTME: Integration tests for the temple monk with the real player and floors: his front guard blocks slashes and
# ABOUTME: shuriken, the Hook breaks it and staggers him, sneak and rear hits land; his glaive outreaches a samurai's.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const MonkScene := preload("res://scenes/temple_monk.tscn")
const FLOOR_TOP := 180.0
const ON_FLOOR_Y := FLOOR_TOP - 16.0
## A second floor, higher up, for a monk Hopmaru isn't standing on.
const LEDGE_TOP := 80.0
const MONK_X := 200.0
const PLAYER_X := 120.0

var player: Player


func before_each() -> void:
	_floor(Vector2(0, FLOOR_TOP + 20.0), Vector2(4000, 40))
	player = PlayerScene.instantiate()
	player.position = Vector2(PLAYER_X, ON_FLOOR_Y)
	add_child_autofree(player)
	await wait_physics_frames(10)


func after_each() -> void:
	for group in ["damage_numbers", "hit_sparks"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()


func _floor(center: Vector2, size: Vector2) -> void:
	var platform: Platform = PlatformScene.instantiate()
	platform.size = size
	platform.position = center
	add_child_autofree(platform)


## A monk standing guard (no patrol) at x on the floor, facing left toward Hopmaru; aware once he has had a look.
func _monk(x: float = MONK_X, y: float = ON_FLOOR_Y) -> TempleMonk:
	var monk: TempleMonk = MonkScene.instantiate()
	monk.tuning = monk.tuning.duplicate()
	monk.tuning.patrol_distance = 0.0
	monk.position = Vector2(x, y)
	add_child_autofree(monk)
	return monk


func _aware_monk() -> TempleMonk:
	var monk := _monk()
	await wait_physics_frames(3)
	assert_true(monk.is_guarded(), "he has noticed Hopmaru, so his guard is up")
	return monk


## A monk on a ledge above Hopmaru's floor, who never notices him.
func _unaware_monk() -> TempleMonk:
	_floor(Vector2(MONK_X, LEDGE_TOP + 20.0), Vector2(200, 40))
	var monk := _monk(MONK_X, LEDGE_TOP - 16.0)
	await wait_physics_frames(3)
	assert_true(monk.is_unaware())
	return monk


func _block_words() -> Array[Node]:
	return get_tree().get_nodes_in_group("damage_numbers").filter(
		func(label: Node) -> bool: return (label as Label).text == "BLOCK")


func test_a_slash_from_his_front_is_blocked() -> void:
	var monk := await _aware_monk()
	Combat.melee_hit(monk, 2, 1.0, &"slash")
	assert_eq(monk.health.hp, 4)
	assert_eq(_block_words().size(), 1, "BLOCK shows the hit struck home and did nothing")


func test_a_shuriken_from_his_front_is_blocked() -> void:
	var monk := await _aware_monk()
	monk.take_hit(1, 1.0)
	assert_eq(monk.health.hp, 4)
	assert_eq(_block_words().size(), 1)


func test_a_slash_from_behind_lands() -> void:
	var monk := await _aware_monk()
	Combat.melee_hit(monk, 2, -1.0, &"slash")
	assert_eq(monk.health.hp, 2)
	assert_eq(_block_words().size(), 0)


func test_a_dive_strike_lands() -> void:
	var monk := await _aware_monk()
	Combat.melee_hit(monk, 2, 1.0, &"dive_strike")
	assert_eq(monk.health.hp, 2)


func test_a_hook_strike_lands_and_breaks_his_guard_for_a_while() -> void:
	var monk := await _aware_monk()
	Combat.melee_hit(monk, 2, 1.0, &"hook")
	assert_eq(monk.health.hp, 2, "the hook strike lands")
	assert_false(monk.is_guarded(), "and breaks his guard")
	Combat.melee_hit(monk, 2, 1.0, &"slash")
	assert_eq(monk.health.hp, 0, "so a slash from his front lands")


## An aware monk with Hopmaru in his reach, once he starts winding up his glaive.
func _winding_up_monk() -> TempleMonk:
	var monk := await _aware_monk()
	var frames := 0
	while monk.brain.state != EnemyBrain.State.WINDUP and frames < 120:
		await wait_physics_frames(1)
		frames += 1
	assert_eq(monk.brain.state, EnemyBrain.State.WINDUP, "Hopmaru is in his reach, so he winds up")
	return monk


func test_a_hook_strike_during_his_wind_up_stops_his_glaive() -> void:
	var monk := await _winding_up_monk()
	Combat.melee_hit(monk, 2, 1.0, &"hook")
	assert_false(monk.brain.state in [EnemyBrain.State.WINDUP, EnemyBrain.State.ATTACK], "he staggers")
	await wait_seconds(monk.tuning.windup_time + monk.tuning.active_time)
	assert_eq(player.health.hp, player.health.max_hp, "his glaive never comes down")


func test_a_blocked_slash_during_his_wind_up_does_not_stop_his_glaive() -> void:
	var monk := await _winding_up_monk()
	Combat.melee_hit(monk, 2, 1.0, &"slash")
	assert_eq(monk.health.hp, 4, "blocked")
	assert_eq(monk.brain.state, EnemyBrain.State.WINDUP)
	await wait_seconds(monk.tuning.windup_time + monk.tuning.active_time)
	assert_eq(player.health.hp, player.health.max_hp - monk.tuning.damage)


func test_a_slash_from_behind_during_his_wind_up_does_not_stop_his_glaive() -> void:
	var monk := await _winding_up_monk()
	Combat.melee_hit(monk, 2, -1.0, &"slash")
	assert_eq(monk.health.hp, 2, "it lands")
	assert_eq(monk.brain.state, EnemyBrain.State.WINDUP, "but only the Hook staggers him")


func test_his_guard_comes_back_after_a_hook_breaks_it() -> void:
	var monk := await _aware_monk()
	Combat.melee_hit(monk, 2, 1.0, &"hook")
	await wait_seconds(monk.monk_tuning.guard_break_time + 0.1)
	assert_true(monk.is_guarded())
	Combat.melee_hit(monk, 1, 1.0, &"slash")
	assert_eq(monk.health.hp, 2, "blocked again")


func test_an_unaware_monk_takes_a_sneak_slash_from_the_front() -> void:
	var monk := await _unaware_monk()
	assert_false(monk.is_guarded(), "unaware, he has no guard")
	Combat.melee_hit(monk, 2, 1.0, &"slash")
	assert_true(monk.health.is_dead(), "2 x 2 fells him")
	assert_eq(_block_words().size(), 0)


func test_an_unaware_monk_takes_a_shuriken() -> void:
	var monk := await _unaware_monk()
	monk.take_hit(1, 1.0)
	assert_eq(monk.health.hp, 3)


func test_a_blocked_spear_charge_does_not_shove_him() -> void:
	var monk := await _aware_monk()
	var start_x := monk.position.x
	Combat.melee_hit(monk, 2, 1.0, &"spear_charge")
	monk.shove(-1.0, 48.0)
	await wait_seconds(0.3)
	assert_eq(monk.position.x, start_x)
	assert_eq(monk.health.hp, 4)


func test_a_blocked_strike_only_cancels_the_shove_that_follows_it() -> void:
	var monk := await _aware_monk()
	var start_x := monk.position.x
	Combat.melee_hit(monk, 2, 1.0, &"spear_charge")
	monk.shove(-1.0, 48.0)
	monk.shove(1.0, 48.0)
	await wait_seconds(0.3)
	assert_gt(monk.position.x, start_x, "a later shove with no blocked strike before it moves him")


func test_a_spear_charge_from_behind_still_shoves_him() -> void:
	var monk := await _aware_monk()
	var start_x := monk.position.x
	Combat.melee_hit(monk, 2, -1.0, &"spear_charge")
	monk.shove(1.0, 48.0)
	await wait_seconds(0.3)
	assert_gt(monk.position.x, start_x)


func test_his_aura_shows_while_his_guard_is_up() -> void:
	var monk := await _aware_monk()
	var aura: GuardAura = monk.get_node("GuardAura")
	await wait_physics_frames(1)
	assert_true(aura.guarded)
	Combat.melee_hit(monk, 2, 1.0, &"hook")
	await wait_physics_frames(2)
	assert_eq(aura.guarded, monk.is_guarded())
	assert_false(aura.guarded, "down with his guard")


func test_his_glaive_reaches_farther_than_a_samurai_s() -> void:
	var monk := _monk()
	player.position.x = MONK_X - 80.0
	await wait_seconds(monk.tuning.windup_time + 0.25)
	assert_eq(player.health.hp, player.health.max_hp - monk.tuning.damage)


func test_chapter_pace_speeds_his_wind_up() -> void:
	var monk := _monk()
	monk.set_pace(0.65)
	assert_almost_eq(monk.brain.tuning.windup_time, 0.6 * 0.65, 0.001)
	assert_true(monk.brain.tuning is TempleMonkTuning)
	assert_true(monk.tuning is TempleMonkTuning)
