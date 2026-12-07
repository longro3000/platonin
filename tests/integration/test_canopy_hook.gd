# ABOUTME: Integration tests for Kagari the Canopy Hook's scene in a walled arena with two ledges, three rings and the real
# ABOUTME: player: waves, shuriken-only phase 1, clangs, ring-to-ring swings, the hook charge (Hopmaru moving freely), defeat.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const RingScene := preload("res://scenes/hook_ring.tscn")
const KagariScene := preload("res://scenes/canopy_hook.tscn")
const FLOOR_Y := 760.0
const LEFT := 900.0
const RIGHT := 1660.0
## Two ledges one jump up; Kagari clings at the height of Hopmaru standing on them.
const LEDGE_TOP := 670.0
const CLING_Y := LEDGE_TOP - 16.0
const LEFT_LEDGE := Vector2(960, 1180)
const RIGHT_LEDGE := Vector2(1380, 1600)
const RINGS: Array[Vector2] = [Vector2(1090, 542), Vector2(1280, 542), Vector2(1470, 542)]
## Hopmaru's center standing on the floor.
const ON_FLOOR_Y := FLOOR_Y - 16.0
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
	for ledge in [LEFT_LEDGE, RIGHT_LEDGE]:
		_platform(Vector2((ledge.x + ledge.y) / 2.0, LEDGE_TOP + 16), Vector2(ledge.y - ledge.x, 32))
	var rings: Array[NodePath] = []
	for ring_at in RINGS:
		var ring: HookRing = RingScene.instantiate()
		ring.position = ring_at
		_add(ring)
		rings.append(ring.get_path())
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
	boss.ring_paths = rings
	boss.prepare(0, LEFT, RIGHT)
	watch_signals(boss)
	await wait_physics_frames(3)


## Every step before the move a test is after, made short.
func _quick(extra: Dictionary = {}) -> Dictionary:
	var timings := {"cling_time": 0.1, "fan_windup": 0.1, "wave_pause": 0.1, "swing_leap_time": 0.1,
		"swing_arc_time": 0.25, "roar_time": 0.1,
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


## How far sideways Kagari swinging in is when Hopmaru jumps to meet him with a jump slash.
const JUMP_SLASH_LEAD := 120.0


func _block_words() -> Array[Node]:
	return get_tree().get_nodes_in_group("damage_numbers").filter(
		func(label: Node) -> bool: return (label as Label).text == "BLOCK")


## On the right ledge's wall end, at his height.
func _beside_him() -> Vector2:
	return Vector2(RIGHT_LEDGE.y - 10.0, CLING_Y)


## One frame of meeting his charge: face him, and dash into him once he is close.
func _dash_at_the_charge() -> void:
	var toward := 1.0 if boss.global_position.x > player.global_position.x else -1.0
	if player.facing() != toward and not player.is_dashing():
		var action := &"move_right" if toward > 0.0 else &"move_left"
		await _tap(action)
	elif boss.global_position.distance_to(player.global_position) < 90.0 and not player.is_dashing():
		await _tap(&"dash")
	await wait_physics_frames(1)


func _swing_time() -> float:
	return 2.0 * boss.kagari_tuning.swing_leap_time + RINGS.size() * boss.kagari_tuning.swing_arc_time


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
		assert_gt(star.landing_spot().x, LEFT + 100.0, "the far corner of the clearing is out of reach")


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
	assert_eq(_block_words().size(), 1, "BLOCK shows the hit struck home and did nothing")
	assert_gt((boss.get_node("GuardAura") as GuardAura).flash_amount(), 0.0, "his guard flashes")


func test_his_guard_shows_while_he_clings_and_drops_while_he_swings() -> void:
	await _arena(Vector2(LEFT + 30.0, ON_FLOOR_Y), _quick({"small_fan_speed": 1.0, "big_fan_speed": 1.0,
		"swing_arc_time": 0.45}))
	var guard := boss.get_node("GuardAura") as GuardAura
	assert_false(guard.visible, "not before the fight")
	boss.start_fight()
	await wait_seconds(GuardAura.FADE_TIME + 0.05)
	assert_true(guard.visible, "up while he clings")
	assert_true(await _until_state(KagariBrain.State.SWING))
	await wait_seconds(GuardAura.FADE_TIME + 0.05)
	assert_false(guard.visible, "down mid-swing: his opening")


func test_a_star_that_cannot_hurt_him_says_block_too() -> void:
	await _to_phase_two(Vector2(1300, ON_FLOOR_Y))
	assert_true(await _until_state(KagariBrain.State.CLING))
	var hp := boss.health.hp
	boss.take_hit(2, 1.0)
	assert_eq(boss.health.hp, hp)
	assert_eq(_block_words().size(), 1)


func test_his_swing_costs_hopmaru_standing_on_a_ledge_under_a_ring_a_heart() -> void:
	await _arena(Vector2(RINGS[2].x, CLING_Y), _quick({"small_fan_speed": 1.0, "big_fan_speed": 1.0}))
	boss.start_fight()
	assert_true(await _until_state(KagariBrain.State.SWING))
	var hp := player.health.hp
	await wait_seconds(_swing_time())
	assert_lt(player.health.hp, hp)


func test_his_rope_hangs_from_the_ring_he_swings_on() -> void:
	await _arena(Vector2(LEFT + 30.0, ON_FLOOR_Y), _quick({"small_fan_speed": 1.0, "big_fan_speed": 1.0}))
	boss.start_fight()
	assert_true(await _until_state(KagariBrain.State.SWING))
	var anchors: Array[Vector2] = []
	while boss.brain.is_swinging():
		await wait_physics_frames(1)
		var rope := boss.get_node("Rope") as Line2D
		if boss.brain.is_on_rope():
			assert_true(rope.visible)
			if not rope.points[1] in anchors:
				anchors.append(rope.points[1])
	assert_eq(anchors, [RINGS[2], RINGS[1], RINGS[0]] as Array[Vector2], "ring to ring, right to left")


func test_hopmaru_on_the_floor_is_safe_from_the_swing() -> void:
	await _arena(Vector2(RINGS[1].x, ON_FLOOR_Y), _quick({"small_fan_speed": 1.0, "big_fan_speed": 1.0}))
	boss.start_fight()
	assert_true(await _until_state(KagariBrain.State.SWING))
	var hp := player.health.hp
	await wait_seconds(_swing_time() + 0.1)
	assert_eq(player.health.hp, hp)


func test_a_jump_slash_mid_swing_hurts_him_and_makes_the_rest_of_that_swing_harmless() -> void:
	await _arena(Vector2(RINGS[1].x, CLING_Y), _quick({"small_fan_speed": 1.0, "big_fan_speed": 1.0,
		"swing_arc_time": 0.45}))
	boss.start_fight()
	assert_true(await _until_state(KagariBrain.State.SWING))
	var hp := boss.health.hp
	boss.take_strike(2, -1.0, &"spin")
	assert_eq(boss.health.hp, hp - 2)
	assert_eq(_block_words().size(), 0)
	var hearts := player.health.hp
	await wait_physics_frames(2)
	assert_eq((boss.get_node("Visual/Sprite") as AnimatedSprite2D).animation, &"hurt", "he flinches")
	await wait_seconds(_swing_time())
	assert_eq(player.health.hp, hearts, "flinching, he swings past Hopmaru under the middle ring")


func test_a_real_jump_slash_timed_as_he_swings_in_strikes_him_and_costs_hopmaru_nothing() -> void:
	await _arena(Vector2(RINGS[2].x - 40.0, CLING_Y), _quick({"small_fan_speed": 1.0, "big_fan_speed": 1.0,
		"swing_leap_time": 0.2, "swing_arc_time": 0.45}))
	boss.start_fight()
	assert_true(await _until_state(KagariBrain.State.SWING))
	var hp := boss.health.hp
	var hearts := player.health.hp
	var jumped := false
	var slashed := false
	while boss.brain.is_swinging() and not slashed:
		var gap := boss.global_position - player.global_position
		if not jumped and gap.x < JUMP_SLASH_LEAD:
			jumped = true
			await _tap(&"jump")
		elif jumped and gap.length() < player.combat.spin_radius + 10.0:
			slashed = true
			await _tap(&"slash")
		else:
			await wait_physics_frames(1)
	await wait_seconds(_swing_time())
	assert_eq(boss.health.hp, hp - player.combat.spin_damage, "the jump slash lands")
	assert_eq(player.health.hp, hearts, "and his swing no longer hurts")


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


func test_an_undodged_charge_costs_a_heart() -> void:
	await _to_phase_two(Vector2(1300, ON_FLOOR_Y))
	assert_true(await _until_state(KagariBrain.State.LATCH))
	var hp := player.health.hp
	assert_true(await _until_state(KagariBrain.State.RETURN))
	assert_eq(player.health.hp, hp - 1)


func test_hooked_hopmaru_still_runs() -> void:
	await _arena(Vector2(1200, ON_FLOOR_Y), _quick({"latch_time": 1.0}))
	boss.start_fight()
	await wait_physics_frames(2)
	boss.take_hit(8, -1.0)
	assert_true(await _until_state(KagariBrain.State.LATCH))
	var x := player.global_position.x
	_send(&"move_left", true)
	await wait_physics_frames(15)
	_send(&"move_left", false)
	assert_lt(player.global_position.x, x - 40.0, "the hook doesn't hold him in place")


func test_hooked_mid_jump_hopmaru_falls_back_down_instead_of_hanging() -> void:
	await _arena(Vector2(1200, ON_FLOOR_Y), _quick({"latch_time": 1.5}))
	boss.start_fight()
	await wait_physics_frames(2)
	boss.take_hit(8, -1.0)
	assert_true(await _until_state(KagariBrain.State.HOOK_WINDUP))
	await _tap(&"jump")
	assert_true(await _until_state(KagariBrain.State.LATCH))
	var highest := player.global_position.y
	var landed := false
	while boss.brain.state == KagariBrain.State.LATCH:
		await wait_physics_frames(1)
		highest = minf(highest, player.global_position.y)
		landed = landed or (highest < ON_FLOOR_Y - 20.0 and player.is_on_floor())
	assert_lt(highest, ON_FLOOR_Y - 20.0, "he was in the air when the hook caught him")
	assert_true(landed, "and came back down while the hook was still latched")


func test_a_dash_as_he_arrives_crashes_him_and_a_jump_slash_then_lands() -> void:
	await _to_phase_two(Vector2(1300, ON_FLOOR_Y))
	assert_true(await _until_state(KagariBrain.State.CHARGE))
	var frames := 0
	while boss.brain.state == KagariBrain.State.CHARGE and frames < 120:
		await _dash_at_the_charge()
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
		await _dash_at_the_charge()
	boss.take_strike(8, 1.0, &"spin")
	assert_eq(boss.brain.phase, 3)
	assert_true(await _until_state(KagariBrain.State.STALK))
	assert_almost_eq(boss.global_position.y, FLOOR_Y - KagariBrain.HALF.y, 0.5, "down on the floor")
	var hp := boss.health.hp
	boss.take_strike(2, 1.0, &"slash")
	assert_eq(boss.health.hp, hp)
	boss.take_strike(2, 1.0, &"dash_slash")
	assert_eq(boss.health.hp, hp - 2)


func test_defeat_drops_him_to_the_floor() -> void:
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
		await _dash_at_the_charge()
	boss.take_strike(2, 1.0, &"spin")
	assert_signal_emitted(boss, "defeated")
	await wait_seconds(KagariBrain.DEFEAT_FALL_TIME + 0.1)
	assert_almost_eq(boss.global_position.y, FLOOR_Y - KagariBrain.HALF.y, 0.5)
