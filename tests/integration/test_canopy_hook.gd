# ABOUTME: Integration tests for Kagari the Canopy Hook's scene in a small walled arena with walkways and the real player:
# ABOUTME: shuriken waves, shuriken-only phase 1, clanging ground slashes, the swing, the hook charge and its crash, defeat.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const RingScene := preload("res://scenes/hook_ring.tscn")
const KagariScene := preload("res://scenes/canopy_hook.tscn")
const FLOOR_Y := 760.0
const LEFT := 900.0
const RIGHT := 1900.0
const CLING_Y := 464.0
const RING := Vector2(1400, 178)
## Hopmaru's center standing on the floor, and on the right walkway right next to Kagari's wall.
const ON_FLOOR_Y := FLOOR_Y - 16.0
const WALKWAY_TOP := 480.0
const ACTIONS := ["move_left", "move_right", "jump", "dash", "slash", "throw"]

var boss: CanopyHook
var player: Player
var nodes: Array[Node] = []


func after_each() -> void:
	for action in ACTIONS:
		Input.action_release(action)
	for node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	for group in ["damage_numbers", "hit_sparks", "thrown_stars", "dash_shadows", "shurikens"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()


func _add(node: Node) -> void:
	add_child(node)
	nodes.append(node)


func _platform(center: Vector2, size: Vector2) -> Platform:
	var platform: Platform = PlatformScene.instantiate()
	platform.size = size
	platform.position = center
	_add(platform)
	return platform


## Builds the arena with Hopmaru at `at` (his center). timings overrides tuning values so a test reaches a move sooner.
func _arena(at: Vector2, timings: Dictionary = {}) -> void:
	_platform(Vector2((LEFT + RIGHT) / 2.0, FLOOR_Y + 20), Vector2(RIGHT - LEFT + 200, 40))
	_platform(Vector2(LEFT - 20, FLOOR_Y - 300), Vector2(40, 600))
	_platform(Vector2(RIGHT + 20, FLOOR_Y - 300), Vector2(40, 600))
	_platform(Vector2(LEFT + 100, WALKWAY_TOP + 16), Vector2(160, 32))
	_platform(Vector2(RIGHT - 100, WALKWAY_TOP + 16), Vector2(160, 32))
	var ring: HookRing = RingScene.instantiate()
	ring.position = RING
	_add(ring)
	player = PlayerScene.instantiate()
	player.position = at
	_add(player)
	boss = KagariScene.instantiate()
	boss.tuning = boss.tuning.duplicate()
	for key in timings:
		boss.tuning.set(key, timings[key])
	boss.floor_y = FLOOR_Y
	boss.cling_y = CLING_Y
	_add(boss)
	boss.ring_path = boss.get_path_to(ring)
	boss.prepare(0, LEFT, RIGHT)
	watch_signals(boss)
	await wait_physics_frames(3)


## Every step before the move a test is after, made short.
func _quick(extra: Dictionary = {}) -> Dictionary:
	var timings := {"cling_time": 0.1, "fan_windup": 0.1, "wave_pause": 0.1, "swing_time": 0.6, "roar_time": 0.1,
		"hook_windup": 0.1, "latch_time": 0.1, "drop_time": 0.1}
	timings.merge(extra, true)
	return timings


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


## Waits (up to `limit` seconds) until the brain is in `state`. True if it got there.
func _until_state(state: KagariBrain.State, limit: float = 5.0) -> bool:
	var frames := 0
	while boss.brain.state != state and frames < limit * 60.0:
		await wait_physics_frames(1)
		frames += 1
	return boss.brain.state == state


func _beside_him() -> Vector2:
	return Vector2(RIGHT - 70.0, WALKWAY_TOP - 16.0)


# --- waiting and phase one ---

func test_he_waits_clinging_to_the_right_wall_until_the_fight_starts() -> void:
	await _arena(Vector2(1300, ON_FLOOR_Y))
	await wait_seconds(1.0)
	assert_eq(boss.global_position, Vector2(RIGHT - KagariBrain.HALF.x, CLING_Y))
	assert_eq(get_tree().get_nodes_in_group("thrown_stars").size(), 0)


func test_hits_before_the_fight_do_nothing() -> void:
	await _arena(Vector2(1300, ON_FLOOR_Y))
	boss.take_hit(3, 1.0)
	assert_eq(boss.health.hp, boss.health.max_hp)


func test_from_the_wall_he_throws_a_wave_of_stars_at_hopmaru() -> void:
	await _arena(Vector2(1300, ON_FLOOR_Y), _quick())
	boss.start_fight()
	assert_true(await _until_state(KagariBrain.State.WAVE_PAUSE))
	var stars := get_tree().get_nodes_in_group("thrown_stars")
	assert_eq(stars.size(), boss.kagari_tuning.small_fan_count)
	var middle: ThrownStar = stars[1]
	var toward := (player.global_position - boss.global_position).normalized()
	var flying := (middle.landing_spot() - boss.global_position).normalized()
	assert_almost_eq(flying.dot(toward), 1.0, 0.01, "the middle star flies straight at him")


func test_his_stars_fade_out_before_they_cross_the_whole_clearing() -> void:
	await _arena(Vector2(LEFT + 60.0, ON_FLOOR_Y), _quick())
	boss.start_fight()
	assert_true(await _until_state(KagariBrain.State.WAVE_PAUSE))
	for star: ThrownStar in get_tree().get_nodes_in_group("thrown_stars"):
		assert_lte(star.landing_spot().distance_to(boss.global_position), boss.kagari_tuning.star_range + 20.0)
		assert_gt(star.landing_spot().x, LEFT + 200.0, "the far side of the clearing is out of reach")


func test_a_shuriken_from_his_height_hurts_him() -> void:
	await _arena(_beside_him(), _quick({"cling_time": 5.0}))
	boss.start_fight()
	_send(&"move_right", true)
	await wait_physics_frames(2)
	_send(&"move_right", false)
	await _tap(&"throw")
	await wait_physics_frames(20)
	assert_eq(boss.health.hp, boss.health.max_hp - player.combat.shuriken_damage)


func test_a_ground_slash_clangs_off_him_and_pushes_hopmaru_back() -> void:
	await _arena(_beside_him(), _quick({"cling_time": 5.0}))
	boss.start_fight()
	_send(&"move_right", true)
	await wait_physics_frames(2)
	_send(&"move_right", false)
	await wait_physics_frames(2)
	var x := player.global_position.x
	await _tap(&"slash")
	await wait_physics_frames(10)
	assert_eq(boss.health.hp, boss.health.max_hp, "no damage")
	assert_signal_emitted(boss, "clanged")
	assert_lt(player.global_position.x, x, "pushed back")


func test_his_swing_costs_hopmaru_standing_in_the_middle_a_heart() -> void:
	await _arena(Vector2(RING.x, ON_FLOOR_Y), _quick())
	boss.start_fight()
	assert_true(await _until_state(KagariBrain.State.SWING))
	var hp := player.health.hp
	await wait_seconds(boss.kagari_tuning.swing_time)
	assert_lt(player.health.hp, hp)


func test_hopmaru_under_a_walkway_is_safe_from_the_swing() -> void:
	await _arena(Vector2(LEFT + 60.0, ON_FLOOR_Y), _quick({"small_fan_speed": 1.0, "big_fan_speed": 1.0}))
	boss.start_fight()
	assert_true(await _until_state(KagariBrain.State.SWING))
	var hp := player.health.hp
	await wait_seconds(boss.kagari_tuning.swing_time + 0.1)
	assert_eq(player.health.hp, hp)


# --- phase two ---

func _to_phase_two(at: Vector2) -> void:
	await _arena(at, _quick())
	boss.start_fight()
	await wait_physics_frames(2)
	boss.take_hit(8, -1.0)
	assert_eq(boss.brain.phase, 2)


func test_two_thirds_down_he_roars_into_phase_two_and_the_bar_marks_both_phases() -> void:
	await _to_phase_two(Vector2(1300, ON_FLOOR_Y))
	assert_signal_emitted_with_parameters(boss, "phase_changed", [2])
	assert_eq(boss.phase_marks(), [2.0 / 3.0, 1.0 / 3.0] as Array[float])


func test_his_hook_holds_hopmaru_and_an_undodged_charge_costs_a_heart() -> void:
	await _to_phase_two(Vector2(1300, ON_FLOOR_Y))
	assert_true(await _until_state(KagariBrain.State.LATCH))
	await wait_physics_frames(1)
	assert_true(player.held_by_hook)
	var hp := player.health.hp
	assert_true(await _until_state(KagariBrain.State.RETURN))
	assert_eq(player.health.hp, hp - 1)
	await wait_physics_frames(1)
	assert_false(player.held_by_hook, "let go")


func test_a_dash_as_he_arrives_crashes_him_and_a_jump_slash_then_lands() -> void:
	await _to_phase_two(Vector2(1300, ON_FLOOR_Y))
	assert_true(await _until_state(KagariBrain.State.CHARGE))
	var frames := 0
	while boss.brain.state == KagariBrain.State.CHARGE and frames < 120:
		if boss.global_position.distance_to(player.global_position) < 90.0 and not player.is_dashing():
			await _tap(&"dash")
		await wait_physics_frames(1)
		frames += 1
	assert_eq(boss.brain.state, KagariBrain.State.STUNNED)
	var hp := boss.health.hp
	boss.take_strike(2, 1.0, &"slash")
	assert_eq(boss.health.hp, hp, "a ground slash still clangs")
	boss.take_strike(2, 1.0, &"spin")
	assert_eq(boss.health.hp, hp - 2)


# --- phase three and defeat ---

func test_in_phase_three_jump_slashes_land_and_ground_slashes_clang() -> void:
	await _to_phase_two(Vector2(1300, ON_FLOOR_Y))
	assert_true(await _until_state(KagariBrain.State.CHARGE))
	while boss.brain.state == KagariBrain.State.CHARGE:
		if boss.global_position.distance_to(player.global_position) < 90.0 and not player.is_dashing():
			await _tap(&"dash")
		await wait_physics_frames(1)
	boss.take_strike(8, 1.0, &"spin")
	assert_eq(boss.brain.phase, 3)
	assert_true(await _until_state(KagariBrain.State.STALK))
	assert_almost_eq(boss.global_position.y, FLOOR_Y - KagariBrain.HALF.y, 0.5, "down on the floor")
	var hp := boss.health.hp
	boss.take_strike(2, 1.0, &"slash")
	assert_eq(boss.health.hp, hp)
	boss.take_strike(2, 1.0, &"dash_slash")
	assert_eq(boss.health.hp, hp - 2)


func test_defeat_drops_him_to_the_floor_and_lets_go_of_hopmaru() -> void:
	await _to_phase_two(Vector2(1300, ON_FLOOR_Y))
	assert_true(await _until_state(KagariBrain.State.LATCH))
	await wait_physics_frames(1)
	boss.take_strike(99, 1.0, &"spin")
	assert_eq(boss.health.hp, 16, "only a stunned Kagari takes a jump slash in phase two")
	boss.health.apply_damage(15)
	boss.take_hit(99, 1.0)
	assert_eq(boss.health.hp, 1, "nor shuriken")
	assert_true(await _until_state(KagariBrain.State.RETURN))
	assert_true(await _until_state(KagariBrain.State.CLING))
	assert_true(await _until_state(KagariBrain.State.CHARGE))
	while boss.brain.state == KagariBrain.State.CHARGE:
		if boss.global_position.distance_to(player.global_position) < 90.0 and not player.is_dashing():
			await _tap(&"dash")
		await wait_physics_frames(1)
	boss.take_strike(2, 1.0, &"spin")
	assert_signal_emitted(boss, "defeated")
	await wait_seconds(KagariBrain.DEFEAT_FALL_TIME + 0.1)
	assert_almost_eq(boss.global_position.y, FLOOR_Y - KagariBrain.HALF.y, 0.5)
	assert_false(player.held_by_hook)
