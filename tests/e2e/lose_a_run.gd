# ABOUTME: End-to-end test for pits and lost runs with real key presses: holding Right into 1-1's first pit costs a heart
# ABOUTME: per fall; the last restarts the level with an extra foe that R keeps and the chapter map sends away again.
extends SceneTree

const MAIN_PATH := "res://scenes/main.tscn"
const E2E_SAVE := "user://e2e_progress.cfg"
const MAX_FRAMES := 2400

enum Step { FALLING, RESTARTED, RESETTING, RESET_LEVEL, ON_MAP, REPLAYING }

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
		Step.RESET_LEVEL:
			_check_reset_level()
		Step.ON_MAP:
			_check_map()
		Step.REPLAYING:
			_check_replay()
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
	if _step == Step.RESETTING:  # R on the restarted level
		_level = fresh
		_go(Step.RESET_LEVEL)
		return
	fresh.restarted.connect(_on_restarted)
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
	_tap(KEY_R)
	_go(Step.RESETTING)


## R restarts the level but keeps the rerun's extra foe; then M leaves for the map.
func _check_reset_level() -> void:
	if _step_frame < 10:
		return
	var foes := _enemies(_level)
	if foes != _original_foes + 1:
		_fail("R restarted 1-1 with %d foes, expected the rerun's %d" % [foes, _original_foes + 1])
		return
	_level.left_for_map.connect(func(map: ChapterMap) -> void: _map = map)
	_tap(KEY_M)
	_go(Step.ON_MAP)


## Back on the map the rerun is over: the extra foe is gone, and playing 1-1 again starts it with its own foes.
func _check_map() -> void:
	if _map == null or not _map.is_listening():
		return
	if _progress.progress.extra_foes(MAIN_PATH) != 0:
		_fail("the map kept 1-1's extra foe")
		return
	_map.level_started.connect(func(level: Level) -> void: _level = level)
	_tap(KEY_ENTER)
	_go(Step.REPLAYING)


func _check_replay() -> void:
	if _step_frame < 10 or _level == null or not _level.is_inside_tree():
		return
	var foes := _enemies(_level)
	if foes != _original_foes:
		_fail("1-1 played again from the map has %d foes, expected its own %d" % [foes, _original_foes])
		return
	print("E2E PASS: %d falls cost %d hearts, the lost run added a foe that R kept, and the map sent it away" % [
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
