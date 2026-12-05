# ABOUTME: End-to-end test for pits and lost runs with real key presses: holding Right into 1-1's first pit costs a heart
# ABOUTME: per fall; the last one restarts the level with an extra foe, which R on the chapter map sends away again.
extends SceneTree

const MAIN_PATH := "res://scenes/main.tscn"
const E2E_SAVE := "user://e2e_progress.cfg"
const MAX_FRAMES := 2400

enum Step { FALLING, RESTARTED, ON_MAP, RESET, DONE }

var _progress: ProgressStore
var _level: Level
var _map: ChapterMap
var _step := Step.FALLING
var _frame := 0
var _step_frame := 0
var _falls := 0
var _hearts_at_start := 0
var _original_foes := 0
var _finished := false


func _initialize() -> void:
	_progress = root.get_node("Progress")
	_progress.use_file(E2E_SAVE, true)
	_level = load(MAIN_PATH).instantiate()
	root.add_child(_level)
	current_scene = _level
	_level.respawned.connect(_on_fell)
	_level.restarted.connect(_on_restarted)


func _physics_process(_delta: float) -> bool:
	if _finished:
		return true
	_frame += 1
	_step_frame += 1
	if _frame > MAX_FRAMES:
		_fail("timed out in step %s after %d falls" % [Step.keys()[_step], _falls])
		return true
	match _step:
		Step.FALLING:
			_fall_again()
		Step.RESTARTED:
			_check_fresh_level()
		Step.ON_MAP:
			_reset_on_map()
		Step.RESET:
			_check_reset()
	return false


func _fall_again() -> void:
	if _frame == 2:
		_hearts_at_start = _level.player.health.max_hp
		_original_foes = _enemies(_level)
		_key(KEY_RIGHT, true)


## Each fall costs one heart and puts Hopmaru back on GroundA, just short of the pit.
func _on_fell() -> void:
	_falls += 1
	var player := _level.player
	var expected := _hearts_at_start - _falls
	if player.health.hp != expected:
		_fail("fall %d left %d hearts, expected %d" % [_falls, player.health.hp, expected])
	elif player.global_position.x > 700.0 or player.global_position.x < 600.0:
		_fail("fall %d brought him back at x=%.0f, not by the pit's edge" % [_falls, player.global_position.x])
	else:
		print("E2E fall %d: back at x=%.0f with %d hearts" % [_falls, player.global_position.x, player.health.hp])


func _on_restarted(fresh: Level) -> void:
	_key(KEY_RIGHT, false)
	if _falls != _hearts_at_start - 1:
		_fail("the run was lost after %d falls, expected the last of %d hearts" % [_falls + 1, _hearts_at_start])
		return
	_level = fresh
	_go(Step.RESTARTED)


func _check_fresh_level() -> void:
	if _step_frame < 10:
		return
	var foes := _enemies(_level)
	if foes != _original_foes + 1:
		_fail("the restarted level has %d foes, expected %d" % [foes, _original_foes + 1])
		return
	if not _level.get_node("HUD/FoesLabel").visible or not _level.get_node("HUD/NoticeLabel").visible:
		_fail("the restarted level does not show its extra foe")
		return
	print("E2E lost the run: 1-1 restarted with %d foes (was %d)" % [foes, _original_foes])
	_level.left_for_map.connect(func(map: ChapterMap) -> void: _map = map)
	_tap(KEY_M)
	_go(Step.ON_MAP)


func _reset_on_map() -> void:
	if _map == null or not _map.is_listening():
		return
	var button: Button = _map.get_node("UI/ResetChapterButton")
	var info: String = _map.get_node("UI/InfoLabel").text
	if not button.visible or not info.contains("+1 extra foe"):
		_fail("the map does not show the extra foe (button %s, info '%s')" % [button.visible, info])
		return
	_tap(KEY_R)
	_go(Step.RESET)


func _check_reset() -> void:
	if _step_frame < 5:
		return
	if _progress.progress.extra_foes(MAIN_PATH) != 0 or _map.get_node("UI/ResetChapterButton").visible:
		_fail("R on the map did not send the extra foe away")
		return
	print("E2E PASS: %d falls cost %d hearts, the lost run added a foe, and R on the map sent it away" % [
		_falls + 1, _hearts_at_start])
	_finished = true
	quit(0)


func _go(next: Step) -> void:
	_step = next
	_step_frame = 0


func _enemies(level: Level) -> int:
	return level.get_children().filter(func(child: Node) -> bool: return child is Enemy).size()


func _key(keycode: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = pressed
	Input.parse_input_event(event)


func _tap(keycode: Key) -> void:
	_key(keycode, true)
	_key(keycode, false)


func _fail(reason: String) -> void:
	printerr("E2E FAIL: " + reason)
	_finished = true
	quit(1)
