# ABOUTME: End-to-end test: boots the real main scene and plays it with real input events until the goal.
# ABOUTME: Run with `godot --headless --fixed-fps 60 -s res://tests/e2e/play_level.gd`; exits 0 on success, 1 on failure.
extends SceneTree

const MAX_FRAMES := 1800
const JUMP_HOLD_FRAMES := 20
## X positions where the bot jumps, in order: first pit, low ledge, high ledge, step block.
const JUMP_AT_X := [640.0, 1260.0, 1440.0, 1900.0]
## Attacks in route order. stop_frames > 0 means stand still for that long after the attack.
## A "brake" step lets go of right for stop_frames without attacking, so the bot drops short of an enemy.
const ATTACKS := [
	{"x": 200.0, "action": &"throw", "stop_frames": 0},   # shuriken at DummyThrowTarget
	{"x": 520.0, "action": &"slash", "stop_frames": 0},   # katana at DummySlashTarget
	{"x": 930.0, "action": &"throw", "stop_frames": 0},   # shuriken at the archer
	{"x": 1040.0, "action": &"throw", "stop_frames": 0},  # second shuriken finishes the archer
	{"x": 2045.0, "brake": true, "stop_frames": 14},  # let go of right when dropping off the step block
	{"x": 2085.0, "action": &"slash", "stop_frames": 20, "on_floor": true},  # slash once landed beside the samurai
	{"x": 2085.0, "action": &"slash", "stop_frames": 10},  # second slash defeats the samurai
]

var _level: Node
var _frame := 0
var _next_jump := 0
var _jump_hold_left := 0
var _next_attack := 0
var _stop_left := 0
var _enemies_defeated := 0
var _enemy_total := 0
var _finished := false


func _initialize() -> void:
	_level = load("res://scenes/main.tscn").instantiate()
	root.add_child(_level)
	_level.completed.connect(_on_completed)
	_level.respawned.connect(_on_respawned)
	_send("move_right", true)


## Enemies join their group in _ready, which runs after _initialize, so they are watched on the first frame.
func _watch_enemies() -> void:
	for enemy in get_nodes_in_group("enemies"):
		_enemy_total += 1
		enemy.defeated.connect(func() -> void: _enemies_defeated += 1)


func _physics_process(_delta: float) -> bool:
	if _finished:
		return true
	if _frame == 0:
		_watch_enemies()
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
	if _stop_left > 0:
		_stop_left -= 1
		if _stop_left == 0:
			_send("move_right", true)
		return
	if _next_attack >= ATTACKS.size():
		return
	var attack: Dictionary = ATTACKS[_next_attack]
	var player: CharacterBody2D = _level.player
	if player.global_position.x < attack.x:
		return
	if attack.get("on_floor", false) and not player.is_on_floor():
		return
	_next_attack += 1
	if attack.stop_frames > 0:
		_send("move_right", false)
		_stop_left = attack.stop_frames
	if not attack.get("brake", false):
		_tap(attack.action)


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
	if _enemy_total == 0 or _enemies_defeated < _enemy_total:
		var alive := get_nodes_in_group("enemies").map(func(e: Node) -> String: return "%s(hp %d)" % [e.name, e.health.hp])
		_fail("reached the goal with only %d of %d enemies defeated; alive: %s" % [_enemies_defeated, _enemy_total, alive])
		return
	var player: Player = _level.player
	print("E2E PASS: level completed in %d frames; dummies hit=%d/%d; enemies defeated=%d; player hp=%d/%d" % [
		_frame, throw_target.hits_taken, slash_target.hits_taken, _enemies_defeated, player.health.hp, player.health.max_hp])
	_finished = true
	quit(0)


func _on_respawned() -> void:
	_fail("player died or fell into a pit at frame %d (x=%.0f)" % [_frame, _level.player.global_position.x])


func _fail(reason: String) -> void:
	printerr("E2E FAIL: " + reason)
	_finished = true
	quit(1)
