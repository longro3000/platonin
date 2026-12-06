# ABOUTME: Integration tests for Tsukikage the Roof Stalker's scene in a small arena with roofs and the real player:
# ABOUTME: perching and riding roofs, the dive and its punish, tiles, fan, chain, roof slash, harmless touch, phase two, defeat.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const StalkerScene := preload("res://scenes/roof_stalker.tscn")
const STREET_Y := 760.0
const LEFT := 680.0
const RIGHT := 1880.0
## Roof centers (their tops sit 16px above): two low ones and a high one in the middle.
const ROOF_CENTERS := [Vector2(950, 596), Vector2(1280, 516), Vector2(1610, 596)]
const ROOF_WIDTH := 200.0

var boss: RoofStalker
var player: Player
var roofs: Array[Platform] = []
var nodes: Array[Node] = []


func after_each() -> void:
	for action in ["move_left", "move_right", "jump", "dash", "slash"]:
		Input.action_release(action)
	for node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	roofs.clear()
	for group in ["damage_numbers", "hit_sparks", "tile_drops", "thrown_stars", "dash_shadows"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()


func _add(node: Node) -> void:
	add_child(node)
	nodes.append(node)


func _platform(center: Vector2, size: Vector2, travel: Vector2 = Vector2.ZERO) -> Platform:
	var platform: Platform = PlatformScene.instantiate()
	platform.size = size
	platform.position = center
	platform.travel = travel
	platform.travel_speed = 120.0
	platform.end_pause = 0.2
	_add(platform)
	return platform


## Builds the arena. timings overrides tuning values (e.g. {"perch_time": 0.1}) so a test reaches a later move sooner.
func _arena(timings: Dictionary = {}, roof_travel: Vector2 = Vector2.ZERO, player_x: float = 900.0) -> void:
	_platform(Vector2((LEFT + RIGHT) / 2.0, STREET_Y + 20), Vector2(RIGHT - LEFT + 200, 40))
	_platform(Vector2(LEFT - 20, STREET_Y - 300), Vector2(40, 600))
	_platform(Vector2(RIGHT + 20, STREET_Y - 300), Vector2(40, 600))
	for center in ROOF_CENTERS:
		roofs.append(_platform(center, Vector2(ROOF_WIDTH, 32), roof_travel))
	player = PlayerScene.instantiate()
	player.position = Vector2(player_x, STREET_Y - 16)
	_add(player)
	boss = StalkerScene.instantiate()
	boss.tuning = boss.tuning.duplicate()
	for key in timings:
		boss.tuning.set(key, timings[key])
	boss.street_y = STREET_Y
	boss.roof_paths.clear()
	_add(boss)
	for roof in roofs:
		boss.roof_paths.append(boss.get_path_to(roof))
	boss.prepare(0, LEFT, RIGHT)
	watch_signals(boss)
	await wait_physics_frames(3)


## Every step before the move a test is after, made short.
func _quick(extra: Dictionary = {}) -> Dictionary:
	var timings := {"perch_time": 0.1, "dive_windup": 0.1, "dive_time": 0.1, "grounded_time": 0.1,
		"leap_up_time": 0.1, "tiles_windup": 0.1, "fan_windup": 0.1, "recover_time": 0.1, "hop_time": 0.1}
	timings.merge(extra, true)
	return timings


func _wait_for(state: StalkerBrain.State, seconds: float = 8.0) -> bool:
	var t := 0.0
	while boss.brain.state != state and t < seconds:
		await wait_physics_frames(1)
		t += 1.0 / 60.0
	return boss.brain.state == state


## Waits until he winds up `which` (true), or gives up after `seconds`.
func _wait_for_windup(which: StalkerBrain.Move, seconds: float = 10.0) -> bool:
	var t := 0.0
	while t < seconds:
		if boss.brain.state == StalkerBrain.State.WINDUP and boss.brain.move == which:
			return true
		await wait_physics_frames(1)
		t += 1.0 / 60.0
	return false


func _feet() -> Vector2:
	return boss.global_position + Vector2(0, RoofStalker.HALF_HEIGHT)


func _roof_top(i: int) -> Vector2:
	return roofs[i].global_position + Vector2(0, -16)


# --- perching ---

func test_he_waits_on_the_middle_roof_until_the_fight_starts() -> void:
	await _arena()
	await wait_seconds(1.5)
	assert_eq(boss.brain.state, StalkerBrain.State.WAITING)
	assert_almost_eq(_feet(), _roof_top(1), Vector2(0.5, 0.5), "standing on his roof")
	assert_eq(player.health.hp, player.health.max_hp)


func test_he_rides_a_moving_roof() -> void:
	await _arena({}, Vector2(120, 0))
	await wait_seconds(1.0)
	assert_gt(roofs[1].global_position.x, ROOF_CENTERS[1].x + 20.0, "the roof has moved")
	assert_almost_eq(_feet().x, roofs[1].global_position.x, 3.0)


func test_hits_before_the_fight_do_nothing() -> void:
	await _arena()
	boss.take_hit(5, 1.0)
	assert_eq(boss.health.hp, boss.health.max_hp)


# --- the dive strike ---

func test_a_dive_marks_hopmaru_s_spot_then_lands_there_with_a_burst() -> void:
	await _arena()
	boss.start_fight()
	assert_true(await _wait_for_windup(StalkerBrain.Move.DIVE))
	var mark: Node2D = boss.get_node("DiveMark")
	assert_true(mark.visible, "the red mark shows")
	assert_almost_eq(mark.global_position.x, 900.0, 1.0)
	assert_true(await _wait_for(StalkerBrain.State.GROUNDED, 3.0))
	assert_false(mark.visible)
	assert_almost_eq(_feet(), Vector2(900, STREET_Y), Vector2(1, 1), "on the street where the mark was")
	await wait_physics_frames(4)
	assert_eq(player.health.hp, player.health.max_hp - 1, "the burst caught Hopmaru standing on the mark")


func test_stepping_out_of_the_mark_avoids_the_burst() -> void:
	await _arena()
	boss.start_fight()
	await _wait_for_windup(StalkerBrain.Move.DIVE)
	player.global_position.x = 900.0 + boss.tuning.dive_burst_reach + 60.0
	await _wait_for(StalkerBrain.State.GROUNDED, 3.0)
	await wait_physics_frames(6)
	assert_eq(player.health.hp, player.health.max_hp)


func test_after_a_dive_hopmaru_can_punish_him_on_the_street() -> void:
	await _arena()
	boss.start_fight()
	await _wait_for_windup(StalkerBrain.Move.DIVE)
	player.global_position.x = 900.0 - boss.tuning.dive_burst_reach - 60.0
	await _wait_for(StalkerBrain.State.GROUNDED, 3.0)
	var hp := boss.health.hp
	boss.get_node("Hurtbox").take_hit(2, 1.0)
	assert_eq(boss.health.hp, hp - 2, "full damage on the street")


# --- the street moves ---

func test_tile_rain_drops_tiles_with_one_under_hopmaru() -> void:
	await _arena(_quick())
	boss.start_fight()
	assert_true(await _wait_for_windup(StalkerBrain.Move.TILES))
	await wait_physics_frames(1)
	var tiles := get_tree().get_nodes_in_group("tile_drops")
	assert_eq(tiles.size(), boss.tuning.tile_count)
	var under := tiles.filter(func(tile: Node2D) -> bool: return absf(tile.global_position.x - player.global_position.x) < 1.0)
	assert_eq(under.size(), 1, "one right under Hopmaru")


func test_the_fan_throws_stars_down_at_the_street() -> void:
	await _arena(_quick())
	boss.start_fight()
	assert_true(await _wait_for_windup(StalkerBrain.Move.FAN))
	await _wait_for(StalkerBrain.State.ATTACK, 2.0)
	await wait_physics_frames(1)
	var stars := get_tree().get_nodes_in_group("thrown_stars")
	assert_eq(stars.size(), boss.tuning.fan_count)


## Keeps Hopmaru on a ledge high above the street (not one of his roofs) through the moves before the chain, then sets
## him down on the street at x as the chain winds up.
func _wait_out_moves_before_the_chain(x: float) -> void:
	_platform(Vector2(x, 216), Vector2(80, 32))
	player.global_position = Vector2(x, 184)
	assert_true(await _wait_for_windup(StalkerBrain.Move.CHAIN), "the chain winds up")
	player.global_position = Vector2(x, STREET_Y - 16)
	player.velocity = Vector2.ZERO


func _wait_for_chain_near(gap: float) -> bool:
	var t := 0.0
	while t < 12.0:
		if boss.brain.is_chain_sweeping() and absf(boss.brain.chain_front() - player.global_position.x) < gap:
			return true
		await wait_physics_frames(1)
		t += 1.0 / 60.0
	return false


func test_the_chain_sweep_costs_a_standing_hopmaru_a_heart() -> void:
	await _arena(_quick({"chain_windup": 0.3}), Vector2.ZERO, 1200.0)
	boss.start_fight()
	await _wait_out_moves_before_the_chain(1200.0)
	assert_true(await _wait_for_chain_near(400.0))
	await wait_seconds(0.5)
	assert_eq(player.health.hp, player.health.max_hp - 1)


func test_jumping_the_chain_sweep_is_safe() -> void:
	await _arena(_quick({"chain_windup": 0.3}), Vector2.ZERO, 1200.0)
	boss.start_fight()
	await _wait_out_moves_before_the_chain(1200.0)
	assert_true(await _wait_for_chain_near(500.0))
	Input.action_press(&"jump")
	await wait_seconds(0.5)
	Input.action_release(&"jump")
	assert_eq(player.health.hp, player.health.max_hp)


func test_a_dash_slips_through_the_chain_sweep() -> void:
	await _arena(_quick({"chain_windup": 0.3}), Vector2.ZERO, 1200.0)
	boss.start_fight()
	await _wait_out_moves_before_the_chain(1200.0)
	assert_true(await _wait_for_chain_near(90.0))
	Input.action_press(&"dash")
	await wait_physics_frames(1)
	Input.action_release(&"dash")
	await wait_seconds(0.5)
	assert_eq(player.health.hp, player.health.max_hp)


# --- up on his roof ---

func test_landing_on_his_roof_gets_a_roof_slash() -> void:
	await _arena({"perch_time": 3.0})
	boss.start_fight()
	player.global_position = _roof_top(1) + Vector2(-70, -16)
	assert_true(await _wait_for_windup(StalkerBrain.Move.ROOF_SLASH, 1.0))
	await _wait_for(StalkerBrain.State.RECOVER, 2.0)
	assert_eq(player.health.hp, player.health.max_hp - 1)


func test_touching_him_is_harmless() -> void:
	await _arena({"perch_time": 3.0})
	boss.start_fight()
	player.global_position = boss.global_position + Vector2(0, RoofStalker.HALF_HEIGHT - 16)
	await wait_physics_frames(10)
	assert_eq(player.health.hp, player.health.max_hp)
	assert_null(boss.get_node_or_null("Contact"), "no touch hazard at all")


# --- phase two and defeat ---

func test_half_health_roars_into_phase_two_and_speeds_up_the_roofs() -> void:
	await _arena()
	boss.start_fight()
	await wait_physics_frames(2)
	boss.take_hit(boss.health.max_hp / 2, 1.0)
	assert_signal_emitted_with_parameters(boss, "phase_changed", [2])
	assert_eq(boss.brain.state, StalkerBrain.State.ROAR)
	for roof in roofs:
		assert_eq(roof.speed_scale, boss.tuning.phase_two_roof_speed)


func test_defeat_drops_him_to_the_street_and_ends_his_threat() -> void:
	await _arena({"perch_time": 3.0})
	boss.start_fight()
	await wait_physics_frames(2)
	boss.take_hit(boss.health.max_hp, 1.0)
	assert_signal_emitted(boss, "defeated")
	await wait_seconds(0.8)
	assert_almost_eq(_feet().y, STREET_Y, 1.0, "fallen to the street")
	assert_eq(boss.get_node("Visual/Sprite").animation, &"defeated")
	player.global_position = boss.global_position + Vector2(0, RoofStalker.HALF_HEIGHT - 16)
	await wait_physics_frames(4)
	assert_eq(player.health.hp, player.health.max_hp, "touching him no longer hurts")
