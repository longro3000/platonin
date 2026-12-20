# ABOUTME: Integration tests for finishing and leaving a chapter level: the HUD names it, reaching the gate saves it as
# ABOUTME: cleared and returns to the chapter map after a short pause, and the Map key or button leaves without clearing.
extends GutTest

const CHAPTER_PATH := "res://resources/chapter_1.tres"
## Short pause used in these tests so they run quickly.
const TEST_DELAY := 0.2

var chapter: Chapter
var level: Level
var map: ChapterMap


func before_each() -> void:
	chapter = load(CHAPTER_PATH)
	map = null
	Progress.clear()


func after_each() -> void:
	if is_instance_valid(map):
		map.free()
	Progress.clear()


func _load_level(index: int) -> void:
	level = load(chapter.levels[index]).instantiate()
	level.advance_delay = TEST_DELAY
	add_child_autofree(level)
	level.left_for_map.connect(func(next: ChapterMap) -> void: map = next)
	await wait_physics_frames(2)


func _reach_goal() -> void:
	level.player.global_position = level.goal.global_position
	await wait_physics_frames(3)


func _press(action: StringName) -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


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


func test_shipped_pause_before_the_map_is_short() -> void:
	var shipped: Level = load(chapter.levels[0]).instantiate()
	assert_between(shipped.advance_delay, 0.5, 3.0)
	shipped.free()


func test_reaching_the_gate_saves_the_level_as_cleared() -> void:
	await _load_level(1)
	assert_false(Progress.progress.is_cleared(chapter.levels[1]))
	await _reach_goal()
	assert_true(Progress.progress.is_cleared(chapter.levels[1]))


func test_reaching_the_gate_returns_to_the_map_after_the_pause() -> void:
	await _load_level(0)
	await _reach_goal()
	assert_eq(level.complete_label.text, "Level complete!")
	assert_null(map, "waits before leaving")
	await wait_seconds(TEST_DELAY + 0.1)
	assert_not_null(map, "back on the chapter map")
	assert_eq(map.just_cleared, chapter.levels[0], "the map knows which level was just cleared")
	assert_eq(map.get_parent(), self)
	assert_false(is_instance_valid(level) and level.is_inside_tree(), "the level leaves the tree")


func test_last_level_ends_the_chapter_then_returns_to_the_map() -> void:
	await _load_level(chapter.levels.size() - 1)
	await _reach_goal()
	assert_eq(level.complete_label.text, "Chapter complete!")
	await wait_seconds(TEST_DELAY + 0.1)
	assert_not_null(map)


func test_reset_during_the_pause_replays_the_same_level() -> void:
	await _load_level(0)
	var restarted: Array[Level] = []
	level.restarted.connect(func(next: Level) -> void: restarted.append(next))
	await _reach_goal()
	level.restart()
	await wait_seconds(TEST_DELAY + 0.1)
	assert_eq(restarted.size(), 1)
	assert_eq(restarted[0].scene_file_path, chapter.levels[0])
	assert_null(map, "a reset cancels leaving for the map")
	restarted[0].free()


func test_map_key_leaves_for_the_map_without_clearing() -> void:
	await _load_level(0)
	_press(&"map")
	await wait_physics_frames(2)
	assert_not_null(map)
	assert_eq(map.just_cleared, "")
	assert_false(Progress.progress.is_cleared(chapter.levels[0]))


func test_map_key_is_bound_to_m_and_escape() -> void:
	var keys := InputMap.action_get_events(&"map").filter(func(e: InputEvent) -> bool: return e is InputEventKey).map(func(e: InputEvent) -> int: return e.physical_keycode)
	assert_has(keys, KEY_M)
	assert_has(keys, KEY_ESCAPE)


func test_hud_map_button_leaves_for_the_map() -> void:
	await _load_level(0)
	var button: Button = level.get_node("HUD/MapButton")
	button.pressed.emit()
	await wait_physics_frames(2)
	assert_not_null(map)
