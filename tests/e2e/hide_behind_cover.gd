# ABOUTME: End-to-end test for line of sight: RouteBot hides behind the crate (archer must not draw), then left of the
# ABOUTME: step block (samurai must not notice); hopping down in front of the samurai must get him spotted.
extends SceneTree

const RouteBot := preload("res://tests/e2e/route_bot.gd")
const MAX_FRAMES := 1800
## Behind the crate on GroundB: stop once this close to the crate's left face. Must be wider than RouteBot's
## OBSTACLE_PROBE gap (24px from the player's center, 8px from his edge), or the bot hops onto the crate first,
## where the archer can rightly see him over it.
const CRATE_STOP_GAP := 14.0
const CRATE_HIDE_FRAMES := 90
## Where the bot stops: on GroundC, left of the StepBlock (x 1960..2040) that stands between it and the samurai.
const HIDE_AT_X := 1880.0
const HIDE_FRAMES := 120
## Climbing up: jump while holding right, and let go once over the middle of the block, to stand on top of it (off
## the samurai's platform, so out of his sight).
const CLIMB_HOLD_FRAMES := 20
const BLOCK_TOP_X := 1990.0
## Foes notice Hopmaru only ahead of them: hop down once the samurai walks toward the block and is this close to it,
## so Hopmaru lands in front of him with room to spare. Let go of right past the block's edge to drop straight down.
const HOP_DOWN_WHEN_SAMURAI_AT := 2160.0
const DROP_AT_X := 2058.0
const REVEALED_AT_X := 2050.0
## Frames the samurai gets to react once the player is in view.
const SPOT_FRAMES := 60

enum Phase { TO_CRATE, BEHIND_CRATE, APPROACH, HIDE, CLIMB, ON_BLOCK, HOP_DOWN, IN_VIEW }

var _level: Level
var _bot: RouteBot
var _samurai: Enemy
var _archer: Enemy
var _phase := Phase.TO_CRATE
var _frame := 0
var _phase_frames := 0
var _post_x := 0.0
var _closest_while_hidden := INF
var _finished := false


func _initialize() -> void:
	# Clearing a level saves progress: keep it out of the player's save file.
	(root.get_node("Progress") as ProgressStore).use_file("user://e2e_progress.cfg", true)
	_level = load("res://scenes/main.tscn").instantiate()
	root.add_child(_level)
	_level.respawned.connect(func() -> void: _fail("player fell at frame %d" % _frame))
	_level.restarted.connect(func(_fresh: Level) -> void: _fail("lost the run at frame %d" % _frame))
	_bot = RouteBot.new(_level)


func _physics_process(_delta: float) -> bool:
	if _finished:
		return true
	if _frame == 0:
		_samurai = _level.get_node("SamuraiGate")
		_archer = _level.get_node("ArcherGroundB")
		_post_x = _samurai.global_position.x
	_frame += 1
	_phase_frames += 1
	if _frame > MAX_FRAMES:
		_fail("timed out in phase %s at x=%.0f" % [Phase.keys()[_phase], _level.player.global_position.x])
		return true
	match _phase:
		Phase.TO_CRATE:
			_to_crate()
		Phase.BEHIND_CRATE:
			_behind_crate()
		Phase.APPROACH:
			_approach()
		Phase.HIDE:
			_hide()
		Phase.CLIMB:
			_climb()
		Phase.ON_BLOCK:
			_wait_on_block()
		Phase.HOP_DOWN:
			_hop_down()
		Phase.IN_VIEW:
			_watch_samurai_react()
	return false


func _to_crate() -> void:
	var player := _level.player
	var crate: StaticBody2D = _level.get_node("CoverCrate")
	var crate_left := crate.global_position.x - 16.0
	if player.is_on_floor() and player.standing_on() == _level.get_node("GroundB") \
			and player.global_position.x + 16.0 >= crate_left - CRATE_STOP_GAP:
		_release_moves()
		_enter(Phase.BEHIND_CRATE)
		return
	_bot.step()


func _behind_crate() -> void:
	if _archer.brain.state != EnemyBrain.State.IDLE:
		_fail("archer drew on Hopmaru hiding behind the crate (player at %s)" % _level.player.global_position)
		return
	if _phase_frames < CRATE_HIDE_FRAMES:
		return
	print("E2E hide: archer never drew while Hopmaru crouched behind the crate for %d frames" % CRATE_HIDE_FRAMES)
	_bot._move_dir = 0  # the bot let go of both keys while hiding
	_enter(Phase.APPROACH)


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
	if player.global_position.x >= BLOCK_TOP_X:
		_release_moves()
	if player.is_on_floor() and player.standing_on() == _level.get_node("StepBlock"):
		_release_moves()
		_enter(Phase.ON_BLOCK)


func _wait_on_block() -> void:
	var walking_toward_block: bool = (_samurai.get_node("Sprite") as AnimatedSprite2D).flip_h
	if walking_toward_block and _samurai.global_position.x <= HOP_DOWN_WHEN_SAMURAI_AT:
		RouteBot.send(&"move_right", true)
		_enter(Phase.HOP_DOWN)


func _hop_down() -> void:
	var player := _level.player
	if player.global_position.x >= DROP_AT_X:
		_release_moves()
	if player.global_position.x >= REVEALED_AT_X and player.is_on_floor() \
			and player.standing_on() == _level.get_node("GroundC"):
		_release_moves()
		_enter(Phase.IN_VIEW)


func _watch_samurai_react() -> void:
	var chased := _samurai.global_position.x < _post_x - _samurai.tuning.patrol_distance - 4.0
	var attacking := _samurai.brain.state != EnemyBrain.State.IDLE
	if chased or attacking:
		print("E2E PASS: unnoticed behind crate and block; in view the samurai spotted him within %d frames" % _phase_frames)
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
