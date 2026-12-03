# ABOUTME: End-to-end test: boots the real main scene and plays it with real input events until the goal.
# ABOUTME: Run with `godot --headless --fixed-fps 60 -s res://tests/e2e/play_level.gd`; exits 0 on success, 1 on failure.
extends SceneTree

const MAX_FRAMES := 1200
const JUMP_HOLD_FRAMES := 20
## X positions where the bot jumps, in order: first pit, low ledge, high ledge, step block.
const JUMP_AT_X := [640.0, 1260.0, 1440.0, 1900.0]
## X position where the bot throws a shuriken at the first training dummy.
const THROW_AT_X := 200.0
## X position where the bot swings the katana at the second training dummy.
const SLASH_AT_X := 2120.0

var _level: Node
var _frame := 0
var _next_jump := 0
var _jump_hold_left := 0
var _thrown := false
var _slashed := false
var _finished := false


func _initialize() -> void:
	_level = load("res://scenes/main.tscn").instantiate()
	root.add_child(_level)
	_level.completed.connect(_on_completed)
	_level.respawned.connect(_on_respawned)
	_send("move_right", true)


func _physics_process(_delta: float) -> bool:
	if _finished:
		return true
	_frame += 1
	if _frame > MAX_FRAMES:
		_fail("timed out after %d frames at x=%.0f" % [MAX_FRAMES, _level.player.global_position.x])
		return true
	_drive_jump()
	_drive_attacks()
	return false


func _drive_jump() -> void:
	if _jump_hold_left > 0:
		_jump_hold_left -= 1
		if _jump_hold_left == 0:
			_send("jump", false)
		return
	if _next_jump >= JUMP_AT_X.size():
		return
	var player: CharacterBody2D = _level.player
	if player.global_position.x >= JUMP_AT_X[_next_jump] and player.is_on_floor():
		_send("jump", true)
		_jump_hold_left = JUMP_HOLD_FRAMES
		_next_jump += 1


func _drive_attacks() -> void:
	var x: float = _level.player.global_position.x
	if not _thrown and x >= THROW_AT_X:
		_thrown = true
		_tap("throw")
	if not _slashed and x >= SLASH_AT_X:
		_slashed = true
		_tap("slash")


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


func _on_completed() -> void:
	var throw_target: TrainingDummy = _level.get_node("DummyThrowTarget")
	var slash_target: TrainingDummy = _level.get_node("DummySlashTarget")
	if throw_target.hits_taken == 0:
		_fail("reached the goal but the shuriken never hit DummyThrowTarget")
		return
	if slash_target.hits_taken == 0:
		_fail("reached the goal but the katana never hit DummySlashTarget")
		return
	print("E2E PASS: level completed in %d frames; shuriken hit=%d, katana hit=%d" % [_frame, throw_target.hits_taken, slash_target.hits_taken])
	_finished = true
	quit(0)


func _on_respawned() -> void:
	_fail("player fell into a pit at frame %d" % _frame)


func _fail(reason: String) -> void:
	printerr("E2E FAIL: " + reason)
	_finished = true
	quit(1)
