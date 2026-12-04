# ABOUTME: Integration tests for playing through chapter 1: the HUD names the level, reaching the gate moves on
# ABOUTME: to the next level after a short pause, and the last level ends the chapter instead.
extends GutTest

const CHAPTER_PATH := "res://resources/chapter_1.tres"
## Short pause used in these tests so they run quickly.
const TEST_DELAY := 0.2

var chapter: Chapter
var level: Level
var fresh: Level


func before_each() -> void:
	chapter = load(CHAPTER_PATH)
	fresh = null


func after_each() -> void:
	if is_instance_valid(fresh):
		fresh.free()


func _load_level(index: int) -> void:
	level = load(chapter.levels[index]).instantiate()
	level.advance_delay = TEST_DELAY
	add_child_autofree(level)
	level.advanced.connect(func(next: Level) -> void: fresh = next)
	await wait_physics_frames(2)


func _reach_goal() -> void:
	level.player.global_position = level.goal.global_position
	await wait_physics_frames(3)


func test_every_level_belongs_to_chapter_one() -> void:
	for path in chapter.levels:
		var scene: Level = load(path).instantiate()
		assert_eq(scene.chapter, chapter, "%s points at chapter 1" % path)
		assert_ne(scene.level_title, "", "%s has a title" % path)
		scene.free()


func test_hud_names_the_level_by_code_and_title() -> void:
	await _load_level(1)
	var label: Label = level.get_node("HUD/LevelLabel")
	assert_string_contains(label.text, "1-2")
	assert_string_contains(label.text, level.level_title)


func test_shipped_pause_before_the_next_level_is_short() -> void:
	var shipped: Level = load(chapter.levels[0]).instantiate()
	assert_between(shipped.advance_delay, 0.5, 3.0)
	shipped.free()


func test_reaching_the_gate_moves_on_to_the_next_level_after_the_pause() -> void:
	await _load_level(0)
	await _reach_goal()
	assert_eq(level.complete_label.text, "Level complete!")
	assert_null(fresh, "waits before moving on")
	await wait_seconds(TEST_DELAY + 0.1)
	assert_not_null(fresh, "moved on to the next level")
	assert_eq(fresh.scene_file_path, chapter.levels[1])
	assert_eq(fresh.get_parent(), self)
	assert_false(is_instance_valid(level) and level.is_inside_tree(), "old level leaves the tree")


func test_next_level_starts_fresh_with_full_hearts() -> void:
	await _load_level(0)
	level.player.take_hit(2, 1.0)
	await _reach_goal()
	await wait_seconds(TEST_DELAY + 0.1)
	await wait_physics_frames(2)
	assert_eq(fresh.player.health.hp, fresh.player.health.max_hp)
	assert_almost_eq(fresh.player.global_position.x, fresh.spawn_point.global_position.x, 8.0)


func test_last_level_ends_the_chapter_and_stays() -> void:
	await _load_level(chapter.levels.size() - 1)
	await _reach_goal()
	assert_eq(level.complete_label.text, "Chapter complete!")
	await wait_seconds(TEST_DELAY + 0.2)
	assert_null(fresh, "nothing comes after the last level")
	assert_true(level.is_inside_tree())


func test_reset_during_the_pause_replays_the_same_level() -> void:
	await _load_level(0)
	var restarted: Array[Level] = []
	level.restarted.connect(func(next: Level) -> void: restarted.append(next))
	await _reach_goal()
	level.restart()
	await wait_seconds(TEST_DELAY + 0.1)
	assert_eq(restarted.size(), 1)
	assert_eq(restarted[0].scene_file_path, chapter.levels[0])
	assert_null(fresh, "a reset cancels moving on")
	restarted[0].free()
