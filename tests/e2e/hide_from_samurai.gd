# ABOUTME: End-to-end test for line of sight: RouteBot plays to the samurai's ground, hides left of the step block,
# ABOUTME: and the samurai must not notice; climbing over the block into view must get him spotted.
extends SceneTree

const RouteBot := preload("res://tests/e2e/route_bot.gd")
const MAX_FRAMES := 1500
## Where the bot stops: on GroundC, left of the StepBlock (x 1960..2040) that stands between it and the samurai.
const HIDE_AT_X := 1880.0
const HIDE_FRAMES := 120
## Climbing over: jump while holding right, then keep going until past the block.
const CLIMB_HOLD_FRAMES := 20
const REVEALED_AT_X := 2050.0
## Frames the samurai gets to react once the player is in view.
const SPOT_FRAMES := 60

enum Phase { APPROACH, HIDE, CLIMB, IN_VIEW }

var _level: Level
var _bot: RouteBot
var _samurai: Enemy
var _phase := Phase.APPROACH
var _frame := 0
var _phase_frames := 0
var _post_x := 0.0
var _closest_while_hidden := INF
var _finished := false


func _initialize() -> void:
	_level = load("res://scenes/main.tscn").instantiate()
	root.add_child(_level)
	_level.respawned.connect(func() -> void: _fail("player died or fell at frame %d" % _frame))
	_bot = RouteBot.new(_level)


func _physics_process(_delta: float) -> bool:
	if _finished:
		return true
	if _frame == 0:
		_samurai = _level.get_node("SamuraiGate")
		_post_x = _samurai.global_position.x
	_frame += 1
	_phase_frames += 1
	if _frame > MAX_FRAMES:
		_fail("timed out in phase %s at x=%.0f" % [Phase.keys()[_phase], _level.player.global_position.x])
		return true
	match _phase:
		Phase.APPROACH:
			_approach()
		Phase.HIDE:
			_hide()
		Phase.CLIMB:
			_climb()
		Phase.IN_VIEW:
			_watch_samurai_react()
	return false


func _approach() -> void:
	var player := _level.player
	if player.global_position.x >= HIDE_AT_X and player.is_on_floor() and player.standing_on() == _level.get_node("GroundC"):
		_release_moves()
		_enter(Phase.HIDE)
		return
	_bot.step()


func _hide() -> void:
	_closest_while_hidden = minf(_closest_while_hidden, _samurai.global_position.x)
	if _samurai.brain.state != EnemyBrain.State.IDLE:
		_fail("samurai started an attack on a hidden player")
		return
	if _phase_frames < HIDE_FRAMES:
		return
	var beat_left := _post_x - _samurai.tuning.patrol_distance - 4.0
	if _closest_while_hidden < beat_left:
		_fail("samurai left its beat toward a hidden player (reached x=%.0f, beat starts at %.0f)" % [_closest_while_hidden, beat_left])
		return
	print("E2E hide: samurai kept patrolling for %d frames while Hopmaru hid behind the step block" % HIDE_FRAMES)
	RouteBot.send(&"move_right", true)
	RouteBot.send(&"jump", true)
	_enter(Phase.CLIMB)


func _climb() -> void:
	if _phase_frames == CLIMB_HOLD_FRAMES:
		RouteBot.send(&"jump", false)
	var player := _level.player
	if player.global_position.x >= REVEALED_AT_X and player.is_on_floor():
		_release_moves()
		_enter(Phase.IN_VIEW)


func _watch_samurai_react() -> void:
	var chased := _samurai.global_position.x < _post_x - _samurai.tuning.patrol_distance - 4.0
	var attacking := _samurai.brain.state != EnemyBrain.State.IDLE
	if chased or attacking:
		print("E2E PASS: hidden behind the block Hopmaru went unnoticed; in view he was spotted within %d frames" % _phase_frames)
		_finished = true
		quit(0)
	elif _phase_frames > SPOT_FRAMES:
		_fail("samurai ignored Hopmaru standing in plain view at x=%.0f" % _level.player.global_position.x)


func _enter(next: Phase) -> void:
	_phase = next
	_phase_frames = 0


func _release_moves() -> void:
	RouteBot.send(&"move_right", false)
	RouteBot.send(&"move_left", false)


func _fail(reason: String) -> void:
	printerr("E2E FAIL: " + reason)
	_finished = true
	quit(1)
