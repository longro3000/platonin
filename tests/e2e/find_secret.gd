# ABOUTME: End-to-end test for chapter 1's secret heart with real key presses: in 1-4 Hopmaru fights past the samurai, breaks
# ABOUTME: the rampart's wall with J twice, walks in and takes the heart; the map says it is found, and 1-1 has a bonus heart.
extends SceneTree

const SECRET_LEVEL := "res://scenes/levels/level_1_4.tscn"
const E2E_SAVE := "user://e2e_progress.cfg"
const MAX_FRAMES := 2400
## Frames between katana presses while walking toward the rampart, and between the two that break its wall.
const SLASH_EVERY := 14
const BREAK_GAP := 24
## Stop and break the wall once its face is this close ahead of Hopmaru's center.
const WALL_REACH := 24.0

enum Step { WALKING, BREAKING, WALKING_IN, FOUND, ON_MAP, IN_FIRST_LEVEL }

var _progress: ProgressStore
var _level: Level
var _map: ChapterMap
var _step := Step.WALKING
var _frame := 0
var _step_frame := 0
var _base_hearts := 0
var _wall: BreakableWall
var _breaks_pressed := 0
var _finished := false


func _initialize() -> void:
	_progress = root.get_node("Progress")
	_progress.use_file(E2E_SAVE, true)
	_level = load(SECRET_LEVEL).instantiate()
	root.add_child(_level)
	current_scene = _level
	_level.restarted.connect(func(_fresh: Level) -> void: _fail("lost the run on the way to the secret"))
	_wall = _level.get_node("SecretWall")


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
		Step.BREAKING:
			_break_the_wall()
		Step.WALKING_IN:
			_walk_in()
		Step.FOUND:
			_leave_for_map()
		Step.ON_MAP:
			_play_first_level()
		Step.IN_FIRST_LEVEL:
			_check_bonus_heart()
	return false


## Walks right, slashing as it goes to fight past the samurai, until the wall's face is right ahead.
func _walk_and_fight() -> void:
	if _frame == 2:
		_base_hearts = _level.player.health.max_hp
		_key(KEY_RIGHT, true)
	var face := _wall.global_position.x - _wall.size.x / 2.0
	if face - _level.player.global_position.x <= WALL_REACH:
		_key(KEY_RIGHT, false)
		if _wall.hits_left() != BreakableWall.HITS_TO_BREAK:
			_fail("the wall was hit before Hopmaru reached it")
			return
		_go(Step.BREAKING)
		return
	if _frame % SLASH_EVERY == 0:
		_tap(KEY_C)


## Presses J twice, a beat apart; the second press must break the wall.
func _break_the_wall() -> void:
	if _step_frame % BREAK_GAP != 1:
		return
	if _breaks_pressed == 2:
		if not _wall.is_broken():
			_fail("two presses of J left the wall with %d hits to go" % _wall.hits_left())
			return
		print("E2E broke the rampart's wall with J twice at x=%.0f" % _level.player.global_position.x)
		_key(KEY_RIGHT, true)
		_go(Step.WALKING_IN)
		return
	_tap(KEY_J)
	_breaks_pressed += 1


func _walk_in() -> void:
	if _progress.progress.is_secret_found(SECRET_LEVEL):
		_key(KEY_RIGHT, false)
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
	print("E2E PASS: the secret heart behind 1-4's breakable wall raised max hearts to %d, shown on the map and kept in %s" % [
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
