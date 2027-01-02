# ABOUTME: Integration tests for Kasumi once she is freed (4-8 cleared): she follows Hopmaru in every level from its start,
# ABOUTME: blinks back after a pit, waits at a boss arena's entry through the fight, and a replayed 4-8 shows an empty cage.
extends GutTest

const FIRST_LEVEL := "res://scenes/main.tscn"
const PRISON_MAZE := "res://scenes/levels/level_4_5.tscn"
const KAGARI_LEVEL := "res://scenes/levels/level_3_7.tscn"
const ACTIONS := ["move_left", "move_right", "move_up", "move_down", "jump", "dash", "slash", "throw", "hook"]
## Hopmaru's center stands this far above what he stands on.
const STANDING_HEIGHT := 16.0

var level: Level
var fresh: Level


func before_each() -> void:
	Progress.clear()
	Engine.time_scale = 1.0
	level = null
	fresh = null


func after_each() -> void:
	for action in ACTIONS:
		Input.action_release(action)
	for node in [level, fresh]:
		if is_instance_valid(node):
			node.free()
	for group in ["damage_numbers", "hit_sparks", "shockwaves", "tile_drops", "thrown_stars", "dash_shadows"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()
	Progress.clear()
	Engine.time_scale = 1.0


func _open(path: String, replay: bool = false) -> Level:
	var opened: Level = load(path).instantiate()
	opened.is_replay = replay
	add_child(opened)
	opened.restarted.connect(func(next: Level) -> void: fresh = next)
	await wait_physics_frames(3)
	return opened


func _free_her() -> void:
	Progress.mark_cleared(Kasumi.FREED_BY)


func _cage() -> KasumiCage:
	return level.boss_arena.get_node("KasumiCage") as KasumiCage


## Holds Right for frames physics frames, then lets go.
func _walk_right(frames: int) -> void:
	Input.action_press(&"move_right")
	await wait_physics_frames(frames)
	Input.action_release(&"move_right")


## Waits until check() holds, at most seconds; returns whether it did.
func _wait_until(check: Callable, seconds: float) -> bool:
	for i in int(seconds * 60.0):
		if check.call():
			return true
		await wait_physics_frames(1)
	return check.call()


func _assert_she_follows_him_walking_right() -> void:
	var kasumi := level.kasumi()
	assert_not_null(kasumi, "she came along")
	if kasumi == null:
		return
	assert_true(kasumi.is_following(), "she follows him from the start")
	assert_lt(kasumi.global_position.distance_to(level.player.global_position), 64.0, "she starts beside him")
	var start_x := level.player.global_position.x
	var her_start_x := kasumi.global_position.x
	await _walk_right(40)
	assert_gt(level.player.global_position.x, start_x + 48.0, "he really walked")
	assert_gt(kasumi.global_position.x, her_start_x, "she walks after him")
	assert_lt(kasumi.global_position.x, level.player.global_position.x, "she walks behind him")
	# She retraces his path half a second late, so she closes up once he stops.
	await wait_physics_frames(40)
	assert_lt(kasumi.global_position.distance_to(level.player.global_position), 64.0, "she keeps up with him")
	assert_lt(kasumi.global_position.x, level.player.global_position.x, "she stands behind him")


func test_no_kasumi_before_the_prison_pit_is_cleared() -> void:
	level = await _open(FIRST_LEVEL)
	assert_null(level.kasumi())
	assert_eq(level.find_children("*", "Kasumi", true, false).size(), 0, "no Kasumi anywhere in the level")


func test_she_follows_in_an_earlier_level_once_freed() -> void:
	_free_her()
	level = await _open(FIRST_LEVEL)
	await _assert_she_follows_him_walking_right()


func test_she_follows_in_a_prison_maze_once_freed() -> void:
	_free_her()
	level = await _open(PRISON_MAZE)
	await _assert_she_follows_him_walking_right()


func test_she_follows_again_after_a_reset() -> void:
	_free_her()
	level = await _open(FIRST_LEVEL)
	level.restart()
	await wait_physics_frames(3)
	assert_not_null(fresh, "the level reloaded")
	if fresh == null:
		return
	assert_not_null(fresh.kasumi(), "she comes along on a replay too")
	if fresh.kasumi():
		assert_true(fresh.kasumi().is_following())


func test_she_blinks_back_after_a_pit_fall() -> void:
	_free_her()
	level = await _open(FIRST_LEVEL)
	await _walk_right(40)
	await wait_physics_frames(2)
	var kasumi := level.kasumi()
	watch_signals(kasumi)
	level.player.fall_into_pit(level.spawn_point.global_position)
	await wait_physics_frames(2)
	assert_signal_emitted(kasumi, "blinked")
	assert_lt(kasumi.global_position.distance_to(level.player.global_position), 64.0, "she is back beside him")


func test_replaying_the_pit_shows_an_empty_open_cage() -> void:
	_free_her()
	level = await _open(Kasumi.FREED_BY)
	var cage := _cage()
	assert_true(cage.is_open(), "the door stands open")
	assert_false(cage.kasumi().visible, "nobody is inside")
	assert_false(cage.kasumi().is_following(), "the cage's Kasumi stays out of it")
	var floor_top := (level.get_node("Floor") as Platform).world_rect().position.y
	assert_almost_eq(cage.global_position.y + KasumiCage.HALF_HEIGHT, floor_top, 0.5, "it stands on the pit's floor")
	assert_not_null(level.kasumi())
	if level.kasumi():
		assert_ne(level.kasumi(), cage.kasumi(), "the freed Kasumi is her own")
		assert_true(level.kasumi().is_following())


func test_beating_the_guard_again_frees_no_one_twice() -> void:
	_free_her()
	level = await _open(Kasumi.FREED_BY, true)
	var arena := level.boss_arena
	var guard := arena.boss() as SuperGuard
	level.player.respawn_at(Vector2(arena.trigger_x + 40.0, level.spawn_point.global_position.y))
	await wait_physics_frames(3)
	var hurtbox: SuperGuardHurtbox = guard.get_node("Hurtbox")
	while guard.health.hp > 0:
		hurtbox.take_hit(1, 1.0)
	assert_true(arena.is_cleared())
	# Long enough for a cage to drop and open and its card to come up, were it to happen again.
	await wait_seconds(arena.slow_motion_time + 1.2)
	var card: Control = level.get_node("HUD/SkillCard")
	assert_false(card.visible, "no card says she joins again")
	assert_false(_cage().kasumi().visible, "the cage stays empty")
	assert_false(_cage().kasumi().is_following())
	assert_true(level.kasumi().is_following(), "the freed Kasumi follows him on")
	assert_true(level.player.controls_enabled, "nothing holds Hopmaru still")


func test_she_waits_at_the_arena_entry_during_a_boss_fight() -> void:
	_free_her()
	level = await _open(KAGARI_LEVEL, true)
	var arena := level.boss_arena
	var gate_left := arena.entry_gate().world_rect().position.x
	var floor_top := (level.get_node("Clearing") as Platform).world_rect().position.y
	level.player.respawn_at(Vector2(gate_left - 100.0, floor_top - STANDING_HEIGHT))
	await wait_physics_frames(40)
	Input.action_press(&"move_right")
	assert_true(await _wait_until(arena.has_started, 3.0), "walking in starts the fight")
	Input.action_release(&"move_right")
	await wait_physics_frames(30)
	var kasumi := level.kasumi()
	assert_true(kasumi.is_waiting(), "she waits out the fight")
	assert_false(kasumi.is_following())
	assert_lt(kasumi.global_position.x, gate_left, "outside the entry gate, on the side he came from")
	assert_almost_eq(kasumi.global_position.x, gate_left - 48.0, 0.5, "48 px out from the gate")
	assert_almost_eq(kasumi.global_position.y, floor_top - STANDING_HEIGHT, 0.5, "standing on his floor")
	assert_eq((kasumi.get_node("Sprite") as AnimatedSprite2D).animation, &"idle")
	var boss := arena.boss()
	assert_true(await _wait_until(func() -> bool:
		if not arena.is_cleared():
			boss.take_hit(999, boss.facing())
		return arena.is_cleared(), 3.0), "the boss falls")
	await wait_seconds(arena.slow_motion_time + 0.3, "the slow motion ends")
	assert_false(kasumi.is_waiting())
	assert_true(kasumi.is_following(), "she follows him again once the arena is cleared")


func test_the_first_rescue_still_uses_the_cage_s_kasumi() -> void:
	level = await _open(Kasumi.FREED_BY)
	assert_null(level.kasumi(), "no freed Kasumi before the first rescue")
	var cage := _cage()
	assert_false(cage.is_open(), "the cage hangs shut")
	assert_true(cage.kasumi().visible)
	assert_false(cage.kasumi().is_following(), "she waits in the cage")
	assert_eq((cage.kasumi().get_node("Sprite") as AnimatedSprite2D).animation, &"caged")
