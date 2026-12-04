# ABOUTME: End-to-end test for chapter 1: RouteBot plays all five levels back to back, moving on through the real
# ABOUTME: level-complete pause; every level must be cleared without dying and with every enemy defeated.
extends SceneTree

const RouteBot := preload("res://tests/e2e/route_bot.gd")
const CHAPTER_PATH := "res://resources/chapter_1.tres"
## Frames allowed per level, counted from when it loads.
const MAX_LEVEL_FRAMES := 3000
## After the last level, wait this long past its pause to be sure nothing loads.
const SETTLE_FRAMES := 30

var _chapter: Chapter
var _level: Level
var _bot: RouteBot
var _level_frames := 0
var _total_frames := 0
var _cleared: Array[String] = []
var _last_done_frames := -1
var _finished := false


func _initialize() -> void:
	_chapter = load(CHAPTER_PATH)
	_level = load(_chapter.levels[0]).instantiate()
	root.add_child(_level)
	current_scene = _level
	_bot = RouteBot.new(_level)
	_watch(_level)


func _watch(level: Level) -> void:
	level.completed.connect(_on_completed)
	level.respawned.connect(_on_respawned)
	level.advanced.connect(_on_advanced)


func _physics_process(_delta: float) -> bool:
	if _finished:
		return true
	_level_frames += 1
	_total_frames += 1
	if _level_frames > MAX_LEVEL_FRAMES and not _level.is_complete:
		_fail("timed out at x=%.0f" % _level.player.global_position.x)
		return true
	if _last_done_frames >= 0:
		_last_done_frames += 1
		if _last_done_frames > roundi(_level.advance_delay * 60.0) + SETTLE_FRAMES:
			_finish()
			return true
	_bot.step()
	return false


func _on_completed() -> void:
	var alive := get_nodes_in_group("enemies").filter(func(e: Enemy) -> bool: return not e.health.is_dead())
	if not alive.is_empty():
		_fail("reached the gate with enemies still standing: %s" % [alive.map(func(e: Node) -> String: return e.name)])
		return
	var player := _level.player
	var code := _chapter.level_code(_level.scene_file_path)
	_cleared.append(code)
	print("E2E cleared %s %s in %d frames, hp %d/%d" % [
		code, _level.level_title, _level_frames, player.health.hp, player.health.max_hp])
	if _chapter.is_last(_level.scene_file_path):
		if _level.complete_label.text != "Chapter complete!":
			_fail("the last level said %s" % _level.complete_label.text)
			return
		_last_done_frames = 0


func _on_advanced(next: Level) -> void:
	var expected := _chapter.next_after(_level.scene_file_path)
	if next.scene_file_path != expected:
		_fail("moved on to %s, expected %s" % [next.scene_file_path, expected])
		return
	if current_scene != next:
		_fail("the next level did not become the current scene")
		return
	_level = next
	_level_frames = 0
	_bot.restart_on(next)
	_watch(next)


func _on_respawned() -> void:
	_fail("player died or fell at x=%.0f" % _level.player.global_position.x)


func _finish() -> void:
	if _cleared.size() != _chapter.levels.size():
		_fail("cleared only %s" % [_cleared])
		return
	print("E2E PASS: chapter %d cleared (%s) in %d frames" % [_chapter.number, ", ".join(_cleared), _total_frames])
	_finished = true
	quit(0)


func _fail(reason: String) -> void:
	if _finished:
		return
	var where := _chapter.level_code(_level.scene_file_path) if is_instance_valid(_level) else "?"
	printerr("E2E FAIL in %s: %s" % [where, reason])
	_finished = true
	quit(1)
