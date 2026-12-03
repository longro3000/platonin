# ABOUTME: End-to-end test for resetting: plays until the archer falls, presses R, then clicks the HUD reset button.
# ABOUTME: Run with `godot --headless --fixed-fps 60 -s res://tests/e2e/reset_level.gd`; exits 0 on success, 1 on failure.
extends SceneTree

const MAX_FRAMES := 1200
const JUMP_AT_X := 640.0
const JUMP_HOLD_FRAMES := 20
## Shuriken throws that defeat the archer on ground B.
const THROW_AT_X := [930.0, 1040.0]
## Past the archer: where the bot presses R once the archer is down.
const RESET_KEY_AT_X := 1100.0
## Distance the bot runs in the fresh level before clicking the reset button.
const CLICK_AFTER_RUNNING := 150.0

enum Phase { DEFEAT_ARCHER, AFTER_KEY_RESET, AFTER_BUTTON_RESET }

var _level: Level
var _phase := Phase.DEFEAT_ARCHER
var _frame := 0
var _jumped := false
var _jump_hold_left := 0
var _next_throw := 0
var _archer_down := false
var _reset_sent := false
var _enemy_total := 0
var _finished := false


func _initialize() -> void:
	_level = load("res://scenes/main.tscn").instantiate()
	root.add_child(_level)
	current_scene = _level
	_level.restarted.connect(_on_restarted)
	_send("move_right", true)


func _physics_process(_delta: float) -> bool:
	if _finished:
		return true
	if _frame == 0:
		_enemy_total = get_nodes_in_group("enemies").size()
		_level.get_node("ArcherGroundB").defeated.connect(func() -> void: _archer_down = true)
	_frame += 1
	if _frame > MAX_FRAMES:
		_fail("timed out in phase %s at x=%.0f" % [Phase.keys()[_phase], _level.player.global_position.x])
		return true
	match _phase:
		Phase.DEFEAT_ARCHER:
			_drive_to_archer()
		Phase.AFTER_KEY_RESET:
			_drive_to_button_click()
	return false


func _drive_to_archer() -> void:
	var player := _level.player
	if _jump_hold_left > 0:
		_jump_hold_left -= 1
		if _jump_hold_left == 0:
			_send("jump", false)
	elif not _jumped and player.global_position.x >= JUMP_AT_X and player.is_on_floor():
		_send("jump", true)
		_jump_hold_left = JUMP_HOLD_FRAMES
		_jumped = true
	if _next_throw < THROW_AT_X.size() and player.global_position.x >= THROW_AT_X[_next_throw]:
		_next_throw += 1
		_tap("throw")
	if _archer_down and not _reset_sent and player.global_position.x >= RESET_KEY_AT_X:
		_reset_sent = true
		_press_r_key()


func _drive_to_button_click() -> void:
	if _reset_sent:
		return
	if _level.player.global_position.x >= _level.spawn_point.global_position.x + CLICK_AFTER_RUNNING:
		_reset_sent = true
		_click(_level.reset_button.get_global_rect().get_center())


func _on_restarted(fresh: Level) -> void:
	var old: Object = _level
	_level = fresh
	_level.restarted.connect(_on_restarted)
	await physics_frame
	await physics_frame
	var problem := _fresh_level_problem(is_instance_valid(old))
	if problem != "":
		_fail(problem)
		return
	match _phase:
		Phase.DEFEAT_ARCHER:
			print("E2E reset: R key restarted the level at frame %d" % _frame)
			_phase = Phase.AFTER_KEY_RESET
			_reset_sent = false
		Phase.AFTER_KEY_RESET:
			print("E2E PASS: R key and reset button both restored the level (%d enemies, full hearts) by frame %d" % [
				_enemy_total, _frame])
			_finished = true
			quit(0)


## Returns "" when the fresh level is back at its starting state, otherwise what is wrong.
func _fresh_level_problem(old_still_alive: bool) -> String:
	if old_still_alive:
		return "old level was not freed after the reset"
	if current_scene != _level:
		return "fresh level did not become the current scene"
	var player := _level.player
	if absf(player.global_position.x - _level.spawn_point.global_position.x) > 8.0:
		return "player did not restart at the spawn point (x=%.0f)" % player.global_position.x
	if player.health.hp != player.health.max_hp:
		return "player restarted with %d/%d hearts" % [player.health.hp, player.health.max_hp]
	var enemies := get_nodes_in_group("enemies").size()
	if enemies != _enemy_total:
		return "expected %d enemies after reset, found %d" % [_enemy_total, enemies]
	if _level.get_node("DummyThrowTarget").hits_taken != 0:
		return "training dummy kept its hits after reset"
	return ""


func _press_r_key() -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_R
		event.keycode = KEY_R
		event.pressed = pressed
		Input.parse_input_event(event)


## Clicks at a point given in game (viewport) coordinates. Mouse events arrive in window coordinates,
## and the headless window is far smaller than the 1280x720 game, so the point is mapped through the stretch.
func _click(at: Vector2) -> void:
	var window_point := root.get_final_transform() * at
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = window_point
		event.global_position = window_point
		event.pressed = pressed
		Input.parse_input_event(event)


func _tap(action: StringName) -> void:
	_send(action, true)
	await process_frame
	await process_frame
	_send(action, false)


func _send(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)


func _fail(reason: String) -> void:
	printerr("E2E FAIL: " + reason)
	_finished = true
	quit(1)
