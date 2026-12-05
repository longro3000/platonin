# ABOUTME: End-to-end test for chapter 1's secret heart with real key presses: in 1-4 Hopmaru fights past the samurai, walks
# ABOUTME: into the rampart's false wall and takes the heart; the map then says it is found, and 1-1 starts with a bonus heart.
extends SceneTree

const SECRET_LEVEL := "res://scenes/levels/level_1_4.tscn"
const E2E_SAVE := "user://e2e_progress.cfg"
const MAX_FRAMES := 2400
## Frames between katana presses while walking toward the rampart.
const SLASH_EVERY := 14

enum Step { WALKING, FOUND, ON_MAP, IN_FIRST_LEVEL }

var _progress: ProgressStore
var _level: Level
var _map: ChapterMap
var _step := Step.WALKING
var _frame := 0
var _step_frame := 0
var _base_hearts := 0
var _finished := false


func _initialize() -> void:
	_progress = root.get_node("Progress")
	_progress.use_file(E2E_SAVE, true)
	_level = load(SECRET_LEVEL).instantiate()
	root.add_child(_level)
	current_scene = _level
	_level.restarted.connect(func(_fresh: Level) -> void: _fail("lost the run on the way to the secret"))


func _physics_process(_delta: float) -> bool:
	if _finished:
		return true
	_frame += 1
	_step_frame += 1
	if _frame > MAX_FRAMES:
		_fail("timed out in step %s at x=%.0f" % [Step.keys()[_step], _level.player.global_position.x])
		return true
	match _step:
		Step.WALKING:
			_walk_and_fight()
		Step.FOUND:
			_leave_for_map()
		Step.ON_MAP:
			_play_first_level()
		Step.IN_FIRST_LEVEL:
			_check_bonus_heart()
	return false


func _walk_and_fight() -> void:
	if _frame == 2:
		_base_hearts = _level.player.health.max_hp
		_key(KEY_RIGHT, true)
	if _frame % SLASH_EVERY == 0:
		_tap(KEY_C)
	if _progress.progress.is_secret_found(SECRET_LEVEL):
		_key(KEY_RIGHT, false)
		var wall: FalseWall = _level.get_node("SecretWall")
		if not wall.is_revealed():
			_fail("took the heart without being inside the false wall")
			return
		print("E2E found the secret heart at x=%.0f" % _level.player.global_position.x)
		_go(Step.FOUND)


func _leave_for_map() -> void:
	if _step_frame < 5:
		return
	var player := _level.player
	if player.health.max_hp != _base_hearts + 1:
		_fail("max hearts are %d after the secret, expected %d" % [player.health.max_hp, _base_hearts + 1])
		return
	if _level.get_node("HUD/HealthBar").get_child_count() != _base_hearts + 1:
		_fail("the HUD does not show the extra heart")
		return
	_level.left_for_map.connect(func(map: ChapterMap) -> void: _map = map)
	_tap(KEY_M)
	_go(Step.ON_MAP)


func _play_first_level() -> void:
	if _map == null or not _map.is_listening():
		return
	var label: String = _map.get_node("UI/ProgressLabel").text
	if not label.contains("Secret heart: found"):
		_fail("the map says '%s', not that the secret heart is found" % label)
		return
	_map.level_started.connect(func(level: Level) -> void: _level = level)
	_tap(KEY_ENTER)
	_go(Step.IN_FIRST_LEVEL)


func _check_bonus_heart() -> void:
	if _step_frame < 10:
		return
	if _level.scene_file_path == SECRET_LEVEL:
		_fail("Enter did not start a level from the map")
		return
	var player := _level.player
	if player.health.max_hp != _base_hearts + 1 or player.health.hp != _base_hearts + 1:
		_fail("%s starts with %d/%d hearts, expected %d" % [
			_level.scene_file_path, player.health.hp, player.health.max_hp, _base_hearts + 1])
		return
	print("E2E PASS: the secret heart behind 1-4's false wall raised max hearts to %d, shown on the map and kept in %s" % [
		player.health.max_hp, _level.level_label.text])
	_finished = true
	quit(0)


func _go(next: Step) -> void:
	_step = next
	_step_frame = 0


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
