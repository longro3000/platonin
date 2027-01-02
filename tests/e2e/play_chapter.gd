# ABOUTME: End-to-end test for a chapter from the map: the bot picks each level with real key presses, clears it and
# ABOUTME: comes back; locked stops can't be picked; a semi-boss teaches no skill; no Kasumi till 4-8; last says complete.
# Pick the chapter with `-- 2` for chapter 2 (and so on), else 1. Later chapters are reached by walking on into them,
# with every earlier boss's skill learned.
extends SceneTree

const RouteBot := preload("res://tests/e2e/route_bot.gd")
const Routes := preload("res://tests/e2e/routes.gd")
const MAP_PATH := "res://scenes/chapter_map.tscn"
const CAMPAIGN_PATH := "res://resources/campaign.tres"
const E2E_SAVE := "user://e2e_progress.cfg"
## Frames allowed per level, counted from when it loads.
const MAX_LEVEL_FRAMES := 4000
## A boss level takes longer: the intro, then the whole fight.
const MAX_BOSS_LEVEL_FRAMES := 7200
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
## The chapter to clear, and (for any chapter after the first) whether the bot still has to walk on into it.
var _target: Chapter
var _walking_on := false
## How many skills Hopmaru knew as the current level started.
var _skills_at_start := 0
## Whether Kasumi was already freed (4-8 cleared) as the current level started.
var _kasumi_freed_at_start := false


func _initialize() -> void:
	_progress = root.get_node("Progress")
	_progress.use_file(E2E_SAVE, true)
	var campaign: Campaign = load(CAMPAIGN_PATH)
	var args := OS.get_cmdline_user_args()
	_target = campaign.chapters[(int(args[0]) if not args.is_empty() else 1) - 1]
	var map: ChapterMap = load(MAP_PATH).instantiate()
	var earlier := campaign.before(_target)
	if earlier:
		# Every earlier chapter is cleared, and the player has just come back from the last level before this chapter.
		for chapter in campaign.chapters.slice(0, campaign.chapters.find(_target)):
			for path in chapter.levels:
				_progress.mark_cleared(path)
			if chapter.boss_level != "":
				var skill := BossLevels.skill(chapter.boss_level)
				if skill == &"":
					_fail("no boss skill found in %s" % chapter.boss_level)
					return
				print("E2E learned %s from chapter %d's boss" % [skill, chapter.number])
				_progress.learn_skill(skill)
		map.just_cleared = earlier.levels[-1]
		_walking_on = true
	_show_map(map)
	root.add_child(_map)
	current_scene = _map
	# The map picks its chapter when it is ready (after this frame); until the bot walks on, it is the one before.
	_chapter = earlier if earlier else _target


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
	if _walking_on:
		_walk_on_into_target()
		return
	if not _checked_lock:
		_checked_lock = true
		_lock_check_frame = _frames
		_tap(KEY_RIGHT)  # 1-2 is still locked: the cursor must stay put
		return
	if _frames < _lock_check_frame + 4:
		return
	if _expect_stop == 0 and _map.selected != 0:
		_fail("the cursor moved onto locked level %s" % _chapter.level_code(_chapter.levels[1]))
		return
	if _cleared.size() == _chapter.levels.size():
		_finish_on_map()
		return
	if _map.selected == _expect_stop:
		_tap(KEY_ENTER)
		_entering = true


## On the last stop of the chapter before, the way on must be shown, and Right must open the target chapter.
func _walk_on_into_target() -> void:
	if _map.chapter == _target:
		_walking_on = false
		_chapter = _target
		_frames = 0
		print("E2E walked on from the map into chapter %d" % _target.number)
		return
	if not _map.get_node("UI/NextChapterLabel").visible:
		_fail("chapter %d is cleared but the map shows no way on" % (_target.number - 1))
		return
	if _frames % 10 == 1:
		_tap(KEY_RIGHT)


func _play_level() -> void:
	var budget := MAX_BOSS_LEVEL_FRAMES if _level.boss_arena else MAX_LEVEL_FRAMES
	if _frames > budget and not _level.is_complete:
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
	_skills_at_start = _progress.progress.skills().size()
	_kasumi_freed_at_start = _progress.progress.is_cleared(Kasumi.FREED_BY)
	if _bot == null:
		_bot = RouteBot.new(level)
	else:
		_bot.restart_on(level)
	level.completed.connect(_on_completed)
	level.respawned.connect(func() -> void: _fail("player fell at x=%.0f" % level.player.global_position.x))
	level.restarted.connect(func(_fresh: Level) -> void: _fail("lost the run at x=%.0f" % level.player.global_position.x))
	level.left_for_map.connect(_on_back_on_map)


func _on_completed() -> void:
	var off_route: Array = Routes.for_level(_level.scene_file_path).get("off_route", [])
	var alive := LevelFoes.enemies(self).filter(func(e: Enemy) -> bool:
		return not e.health.is_dead() and not off_route.has(String(e.name)))
	if not alive.is_empty():
		_fail("reached the gate with enemies still standing: %s" % [alive.map(func(e: Node) -> String: return e.name)])
		return
	var path := _level.scene_file_path
	if _chapter.is_boss_fight(path) and not _chapter.is_boss(path) and _progress.progress.skills().size() != _skills_at_start:
		_fail("the semi-boss at %s taught a skill" % _chapter.level_code(path))
		return
	# 4-8 itself frees her from her cage; every other level brings her along only once she is free.
	if path != Kasumi.FREED_BY and (_level.kasumi() != null) != _kasumi_freed_at_start:
		_fail("Kasumi %s at %s, but 4-8 was %s" % ["followed" if _level.kasumi() else "was missing",
			_chapter.level_code(path), "cleared" if _kasumi_freed_at_start else "not cleared"])
		return
	if _chapter.is_last(path) and _level.complete_label.text != "Chapter complete!":
		_fail("the chapter's last level says \"%s\"" % _level.complete_label.text)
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
