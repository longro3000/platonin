# ABOUTME: Integration tests for pits and lost runs in the real level: a fall costs a heart and brings Hopmaru back on the
# ABOUTME: last safe ground; losing every heart restarts the level with one extra foe (saved), up to double the foes.
extends GutTest

const MAIN_PATH := "res://scenes/main.tscn"
## Where 1-1 puts its foes, and how many there are.
const ORIGINAL_FOES := 2

var level: Level
var fresh: Level


func before_each() -> void:
	Progress.clear()
	fresh = null
	level = await _open()


func after_each() -> void:
	for node in [level, fresh]:
		if is_instance_valid(node):
			node.free()
	Progress.clear()


func _open() -> Level:
	var opened: Level = load(MAIN_PATH).instantiate()
	add_child(opened)
	opened.restarted.connect(func(next: Level) -> void: _on_restarted(next))
	watch_signals(opened)
	await wait_physics_frames(4)
	return opened


func _on_restarted(next: Level) -> void:
	fresh = next
	fresh.restarted.connect(func(after: Level) -> void: _on_restarted(after))


func _enemies(of: Level) -> Array[Enemy]:
	var found: Array[Enemy] = []
	for child in of.get_children():
		if child is Enemy:
			found.append(child)
	return found


func _stand_at(x: float) -> void:
	level.player.respawn_at(Vector2(x, 560))
	await wait_physics_frames(10)


func _drop_into_pit() -> void:
	level.player.global_position = Vector2(level.player.global_position.x, level.kill_y + 40.0)
	await wait_physics_frames(2)


## Loses a run on whichever level is current, and returns the level that replaces it.
func _lose_run(on: Level) -> Level:
	fresh = null
	on.player.take_hit(on.player.health.max_hp, 1.0)
	await wait_physics_frames(3)
	assert_not_null(fresh, "losing the run should restart the level")
	return fresh


# --- pits ---

func test_falling_into_a_pit_costs_a_heart() -> void:
	await _stand_at(300)
	await _drop_into_pit()
	assert_eq(level.player.health.hp, level.player.health.max_hp - 1)
	assert_eq(level.get_node("HUD/HealthBar").full_hearts(), level.player.health.max_hp - 1)
	assert_signal_emitted(level, "respawned")


func test_a_fall_brings_him_back_on_the_last_safe_ground() -> void:
	await _stand_at(300)
	var stood_at := level.player.global_position
	await _drop_into_pit()
	assert_almost_eq(level.player.global_position.x, stood_at.x, 2.0)
	assert_almost_eq(level.player.global_position.y, stood_at.y, 2.0)


func test_a_fall_never_brings_him_back_onto_a_moving_platform() -> void:
	await _stand_at(300)
	var lift: Platform = level.get_node("Lift")
	level.player.respawn_at(lift.global_position + Vector2(0, -30))
	await wait_physics_frames(10)
	assert_eq(level.player.standing_on(), lift)
	await _drop_into_pit()
	assert_almost_eq(level.player.global_position.x, 300.0, 2.0)


func test_a_fall_is_survivable_while_invulnerable_but_still_costs_a_heart() -> void:
	await _stand_at(300)
	level.player.take_hit(1, 1.0)
	assert_true(level.player.health.is_invulnerable())
	await _drop_into_pit()
	assert_eq(level.player.health.hp, level.player.health.max_hp - 2)


func test_a_fall_on_the_last_heart_loses_the_run() -> void:
	await _stand_at(300)
	level.player.health.lose(level.player.health.max_hp - 1)
	await _drop_into_pit()
	await wait_physics_frames(1)
	assert_not_null(fresh, "the level restarts")
	assert_eq(Progress.progress.extra_foes(MAIN_PATH), 1)


# --- lost runs ---

func test_losing_a_run_restarts_the_level_fresh() -> void:
	var next := await _lose_run(level)
	assert_ne(next, level)
	assert_eq(next.player.health.hp, next.player.health.max_hp)
	assert_almost_eq(next.player.global_position.x, next.spawn_point.global_position.x, 1.0)


func test_losing_a_run_adds_one_extra_foe() -> void:
	var next := await _lose_run(level)
	assert_eq(_enemies(next).size(), ORIGINAL_FOES + 1)
	assert_eq(Progress.progress.extra_foes(MAIN_PATH), 1)


func test_extra_foes_stop_at_double_the_original_foes() -> void:
	var current := level
	for i in ORIGINAL_FOES + 2:
		current = await _lose_run(current)
	assert_eq(_enemies(current).size(), ORIGINAL_FOES * 2)
	assert_eq(Progress.progress.extra_foes(MAIN_PATH), ORIGINAL_FOES)


func test_restarting_with_r_keeps_the_extra_foes() -> void:
	var next := await _lose_run(level)
	fresh = null
	next.restart()
	await wait_physics_frames(2)
	assert_eq(_enemies(fresh).size(), ORIGINAL_FOES + 1)
	assert_eq(Progress.progress.extra_foes(MAIN_PATH), 1, "a restart is not a lost run")


func test_extra_foes_from_earlier_runs_are_there_when_the_level_reopens() -> void:
	level.free()
	Progress.add_extra_foe(MAIN_PATH, ORIGINAL_FOES)
	Progress.add_extra_foe(MAIN_PATH, ORIGINAL_FOES)
	level = await _open()
	assert_eq(_enemies(level).size(), ORIGINAL_FOES * 2)


func test_clearing_the_level_sends_its_extra_foes_away() -> void:
	var next := await _lose_run(level)
	next.player.global_position = next.goal.global_position
	await wait_physics_frames(3)
	assert_true(next.is_complete)
	assert_eq(Progress.progress.extra_foes(MAIN_PATH), 0)
	var rerun := await _open()
	assert_eq(_enemies(rerun).size(), ORIGINAL_FOES, "a rerun of a cleared level starts at its own difficulty")
	rerun.free()


func test_extra_foes_copy_their_originals_and_stand_beside_them() -> void:
	var next := await _lose_run(level)
	var original: Enemy = next.get_node("ArcherGroundB")
	var extra: Enemy = next.get_node("ArcherGroundBExtra")
	assert_eq(extra.scene_file_path, original.scene_file_path)
	assert_eq(extra.tuning, original.tuning)
	assert_eq(extra.position, original.position + Vector2(Level.EXTRA_FOE_OFFSET, 0))


func test_the_hud_counts_extra_foes_only_when_there_are_some() -> void:
	assert_false(level.get_node("HUD/FoesLabel").visible)
	var next := await _lose_run(level)
	var label: Label = next.get_node("HUD/FoesLabel")
	assert_true(label.visible)
	assert_eq(label.text, "Extra foes: 1 / %d" % ORIGINAL_FOES)


func test_a_lost_run_is_announced_on_the_fresh_level() -> void:
	assert_false(level.get_node("HUD/NoticeLabel").visible)
	var next := await _lose_run(level)
	var notice: Label = next.get_node("HUD/NoticeLabel")
	assert_true(notice.visible)
	assert_string_contains(notice.text, "extra foe")
	await wait_seconds(next.notice_time + 0.2)
	assert_false(notice.visible, "the notice fades away")
