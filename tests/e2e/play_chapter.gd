# ABOUTME: End-to-end test for chapter 1 from the map: starting from a fresh save, the bot picks each level on the chapter
# ABOUTME: map with real key presses, clears it, and comes back; locked stops can't be picked, and all five must be cleared.
extends SceneTree

const RouteBot := preload("res://tests/e2e/route_bot.gd")
const MAP_PATH := "res://scenes/chapter_map.tscn"
const E2E_SAVE := "user://e2e_progress.cfg"
## Frames allowed per level, counted from when it loads.
const MAX_LEVEL_FRAMES := 3000
## Frames allowed on the map for the road to light up and Hopmaru to walk to the next stop.
const MAX_MAP_FRAMES := 180

var _progress: ProgressStore
var _chapter: Chapter
var _map: ChapterMap
var _level: Level
var _bot: RouteBot
var _frames := 0
var _total_frames := 0
var _cleared: Array[String] = []
## The stop the bot expects Hopmaru to walk to before it presses Enter.
var _expect_stop := 0
var _checked_lock := false
var _lock_check_frame := 0
## Set once Enter is pressed on the map, until the level starts.
var _entering := false
var _finished := false


func _initialize() -> void:
	_progress = root.get_node("Progress")
	_progress.use_file(E2E_SAVE, true)
	_show_map(load(MAP_PATH).instantiate())
	root.add_child(_map)
	current_scene = _map
	_chapter = _map.chapter


func _show_map(map: ChapterMap) -> void:
	_map = map
	_level = null
	_frames = 0
	_map.level_started.connect(_on_level_started)


func _physics_process(_delta: float) -> bool:
	if _finished:
		return true
	_frames += 1
	_total_frames += 1
	if _level:
		_play_level()
	elif is_instance_valid(_map) and _map.is_inside_tree():
		_use_map()
	return false


func _use_map() -> void:
	if _frames > MAX_MAP_FRAMES:
		_fail("no level started from stop %d on the map (cursor on %d)" % [_expect_stop + 1, _map.selected + 1])
		return
	if _entering or not _map.is_listening():
		return
	if not _checked_lock:
		_checked_lock = true
		_lock_check_frame = _frames
		_tap(KEY_RIGHT)  # 1-2 is still locked: the cursor must stay put
		return
	if _frames < _lock_check_frame + 4:
		return
	if _expect_stop == 0 and _map.selected != 0:
		_fail("the cursor moved onto locked level 1-2")
		return
	if _cleared.size() == _chapter.levels.size():
		_finish_on_map()
		return
	if _map.selected == _expect_stop:
		_tap(KEY_ENTER)
		_entering = true


func _play_level() -> void:
	if _frames > MAX_LEVEL_FRAMES and not _level.is_complete:
		_fail("timed out at x=%.0f" % _level.player.global_position.x)
		return
	_bot.step()


func _on_level_started(level: Level) -> void:
	var expected := _chapter.levels[_expect_stop]
	if level.scene_file_path != expected:
		_fail("the map started %s, expected %s" % [level.scene_file_path, expected])
		return
	_level = level
	_entering = false
	_frames = 0
	if _bot == null:
		_bot = RouteBot.new(level)
	else:
		_bot.restart_on(level)
	level.completed.connect(_on_completed)
	level.respawned.connect(func() -> void: _fail("player died or fell at x=%.0f" % level.player.global_position.x))
	level.left_for_map.connect(_on_back_on_map)


func _on_completed() -> void:
	var alive := get_nodes_in_group("enemies").filter(func(e: Enemy) -> bool: return not e.health.is_dead())
	if not alive.is_empty():
		_fail("reached the gate with enemies still standing: %s" % [alive.map(func(e: Node) -> String: return e.name)])
		return
	var player := _level.player
	var code := _chapter.level_code(_level.scene_file_path)
	_cleared.append(code)
	print("E2E cleared %s %s in %d frames, hp %d/%d" % [
		code, _level.level_title, _frames, player.health.hp, player.health.max_hp])


func _on_back_on_map(map: ChapterMap) -> void:
	if current_scene != map:
		_fail("the map did not become the current scene")
		return
	_show_map(map)
	_expect_stop = mini(_cleared.size(), _chapter.levels.size() - 1)


func _finish_on_map() -> void:
	var saved := ProgressStore.new()
	saved.use_file(E2E_SAVE)
	var on_disk := saved.progress.cleared_count(_chapter)
	saved.free()
	if on_disk != _chapter.levels.size():
		_fail("the save file holds %d cleared levels" % on_disk)
		return
	if not _map.get_node("UI/ChapterCompleteLabel").visible:
		_fail("the map does not show the chapter as complete")
		return
	print("E2E PASS: chapter %d cleared from the map (%s) in %d frames; saved %d/%d" % [
		_chapter.number, ", ".join(_cleared), _total_frames, on_disk, _chapter.levels.size()])
	_progress.clear()
	_finished = true
	quit(0)


func _tap(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)


func _fail(reason: String) -> void:
	if _finished:
		return
	printerr("E2E FAIL: " + reason)
	_progress.clear()
	_finished = true
	quit(1)
