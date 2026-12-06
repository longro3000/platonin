# ABOUTME: Integration tests for chapter 2's hazards on the real player: spikes, crumbling plank floors, swinging
# ABOUTME: logs (a dash passes through) and shoji screens (only a dash or dash slash tears them).
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const SpikesScene := preload("res://scenes/spikes.tscn")
const CrumbleScene := preload("res://scenes/crumbling_floor.tscn")
const LogScene := preload("res://scenes/swinging_log.tscn")
const ShojiScene := preload("res://scenes/shoji_wall.tscn")
## Feet height for the player standing on a floor whose top is at y=180.
const STAND_Y := 164.0
const ACTIONS := ["move_left", "move_right", "jump", "slash", "throw", "dash"]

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


func _spikes(x: float, width: float = 96.0) -> Spikes:
	var spikes: Spikes = SpikesScene.instantiate()
	spikes.width = width
	spikes.position = Vector2(x, 180)
	add_child_autofree(spikes)
	return spikes


func _crumbling(x: float, width: float = 96.0) -> CrumblingFloor:
	var plank: CrumblingFloor = CrumbleScene.instantiate()
	plank.width = width
	plank.position = Vector2(x, 188)  # top edge at y=180, like the floors
	add_child_autofree(plank)
	return plank


func _shoji(x: float) -> ShojiWall:
	var wall: ShojiWall = ShojiScene.instantiate()
	wall.position = Vector2(x, 180 - 48)
	add_child_autofree(wall)
	return wall


# --- spikes ---

func test_running_into_spikes_costs_a_heart_and_knocks_back() -> void:
	_floor(-400, 1000)
	_spikes(200)
	await _spawn(0.0)
	_send(&"move_right", true)
	await wait_seconds(0.8)
	assert_eq(player.health.hp, player.health.max_hp - 1)
	assert_lt(player.global_position.x, 200.0, "knocked back out of them")


func test_spikes_leave_hopmaru_alone_when_he_stays_off_them() -> void:
	_floor(-400, 1000)
	_spikes(200)
	await _spawn(120.0)
	await wait_seconds(0.5)
	assert_eq(player.health.hp, player.health.max_hp)


func test_jumping_over_spikes_is_safe() -> void:
	_floor(-400, 1000)
	_spikes(200, 64.0)
	await _spawn(0.0)
	_send(&"move_right", true)
	while player.global_position.x < 120.0:
		await wait_physics_frames(1)
	_send(&"jump", true)
	await wait_seconds(0.8)
	assert_gt(player.global_position.x, 260.0)
	assert_eq(player.health.hp, player.health.max_hp)


# --- crumbling floor ---

func test_crumbling_floor_holds_then_drops_hopmaru() -> void:
	var plank := _crumbling(0.0)
	await _spawn(0.0)
	assert_true(player.is_on_floor())
	assert_eq(player.standing_on(), plank)
	await wait_seconds(plank.shake_time * 0.5)
	assert_eq(plank.state(), CrumbleTimer.State.SHAKING)
	assert_true(player.is_on_floor(), "still holding while it shakes")
	await wait_seconds(plank.shake_time * 0.5 + 0.3)
	assert_eq(plank.state(), CrumbleTimer.State.FALLEN)
	assert_gt(player.global_position.y, 220.0, "fell through")


func test_crumbling_floor_comes_back() -> void:
	var plank := _crumbling(0.0)
	_floor(-400, 400).position.y = 600  # catch him well below
	await _spawn(0.0)
	await wait_seconds(plank.shake_time + 0.2)
	assert_eq(plank.state(), CrumbleTimer.State.FALLEN)
	await wait_seconds(plank.gone_time)
	assert_eq(plank.state(), CrumbleTimer.State.SOLID)
	assert_false(plank.get_node("CollisionShape2D").disabled)


func test_running_across_crumbling_planks_reaches_the_far_side() -> void:
	_floor(-400, 0)
	for i in 3:
		_crumbling(48.0 + i * 96.0)
	var far := _floor(288, 800)
	await _spawn(-200.0)
	_send(&"move_right", true)
	await wait_seconds(2.2)
	assert_eq(player.standing_on(), far)


# --- swinging log ---

func test_a_swinging_log_knocks_hopmaru_along_its_swing() -> void:
	_floor(-400, 400)
	var swing: SwingingLog = LogScene.instantiate()
	swing.position = Vector2(0, 180 - 16 - swing.rope_length + 6)
	add_child_autofree(swing)
	await _spawn(0.0)
	await wait_physics_frames(2)
	assert_eq(player.health.hp, player.health.max_hp - 1)
	assert_gt(player.velocity.x, 0.0, "the log swings right at the start")


func test_dashing_through_a_swinging_log_is_safe() -> void:
	_floor(-400, 400)
	await _spawn(-80.0)
	var swing: SwingingLog = LogScene.instantiate()
	swing.position = Vector2(0, 180 - 16 - swing.rope_length + 6)
	swing.phase = 0.5  # swinging left, straight at him
	add_child_autofree(swing)
	await _tap(&"move_right")
	await _tap(&"dash")
	await wait_seconds(0.25)
	assert_gt(player.global_position.x, 0.0, "passed under the anchor")
	assert_eq(player.health.hp, player.health.max_hp)


# --- shoji screen ---

func test_shoji_blocks_the_way() -> void:
	_floor(-400, 400)
	_shoji(100.0)
	await _spawn(0.0)
	_send(&"move_right", true)
	await wait_seconds(0.6)
	assert_lt(player.global_position.x, 100.0)


func test_plain_slashes_and_shuriken_do_not_tear_shoji() -> void:
	_floor(-400, 400)
	var wall := _shoji(40.0)
	await _spawn(0.0)
	await _tap(&"slash")
	await wait_seconds(0.5)
	await _tap(&"throw")
	await wait_seconds(0.5)
	assert_false(wall.is_broken())


func test_dashing_into_shoji_tears_through() -> void:
	_floor(-400, 400)
	var wall := _shoji(100.0)
	await _spawn(0.0)
	await _tap(&"dash")
	await wait_seconds(0.3)
	assert_true(not is_instance_valid(wall) or wall.is_broken())
	assert_gt(player.global_position.x, 100.0, "and keeps going")


func test_dash_slash_tears_shoji() -> void:
	_floor(-400, 400)
	var wall := _shoji(110.0)  # out of the dash's reach: only the slash can touch it
	await _spawn(-60.0)
	player.learn_skill(&"spear_charge")  # the dash slash, Z then C in the air, comes with it
	_send(&"jump", true)
	await wait_seconds(0.13)  # just past the dash jump window, so the dash is an air dash
	await _tap(&"dash")
	await _tap(&"slash")
	_send(&"jump", false)
	await wait_seconds(0.4)
	assert_true(not is_instance_valid(wall) or wall.is_broken())


# --- danger zones (where a fall never brings Hopmaru back) ---

func test_spikes_danger_zone_covers_their_hitbox() -> void:
	var spikes := _spikes(100.0, 96.0)
	var zone: Rect2 = spikes.danger_zone()
	assert_true(spikes.is_in_group(Hazard.DANGER_ZONES))
	assert_almost_eq(zone.position.x, 52.0, 0.01)
	assert_almost_eq(zone.end.x, 148.0, 0.01)
	assert_almost_eq(zone.end.y, 180.0, 0.01, "down to the floor")
	assert_lt(zone.position.y, 180.0)


func test_a_log_s_danger_zone_covers_it_all_through_its_swing() -> void:
	var swing: SwingingLog = LogScene.instantiate()
	swing.position = Vector2(300, 0)
	add_child_autofree(swing)
	assert_true(swing.is_in_group(Hazard.DANGER_ZONES))
	var zone: Rect2 = swing.danger_zone()
	var shape: CollisionShape2D = swing.log_node().get_node("CollisionShape2D")
	for frame in 150:
		await wait_physics_frames(1)
		var box := Rect2(shape.global_position - shape.shape.size / 2.0, shape.shape.size)
		assert_true(zone.grow(0.5).encloses(box), "log inside its zone on frame %d" % frame)
		if not zone.grow(0.5).encloses(box):
			return
