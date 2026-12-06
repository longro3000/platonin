# ABOUTME: End-to-end test for sneak attacks: RouteBot plays 1-1 to the step block, waits until the gate samurai
# ABOUTME: patrols away, climbs over behind him and slashes once: a 4!! sneak attack fells the 4 HP samurai unaware.
extends SceneTree

const RouteBot := preload("res://tests/e2e/route_bot.gd")
const MAX_FRAMES := 2400
## Where the bot hides: on GroundC, left of the StepBlock (x 1960..2040) that hides it from the samurai.
const HIDE_AT_X := 1880.0
## Climb over just as the samurai, walking away to the right, gets this far into his beat (within BEAT_WINDOW px, so
## on a fresh walk away): over the second the climb takes he walks clear of where Hopmaru lands (about x 2110), and
## Hopmaru catches him before he turns back at the far end of his beat.
const BEAT_INTO := 25.0
const BEAT_WINDOW := 6.0
## Let go of right once past the block's right edge (x 2040) by half his width, to drop straight down behind it.
const DROP_AT_X := 2058.0
## Climbing over: jump while holding right for this many frames.
const CLIMB_HOLD_FRAMES := 20
## Slash once Hopmaru's center is this close behind the samurai's.
const SLASH_GAP := 44.0
## Frames the slash gets to land.
const HIT_FRAMES := 20

enum Phase { APPROACH, WAIT, CLIMB, CREEP, SLASH }

var _level: Level
var _bot: RouteBot
var _samurai: Enemy
var _phase := Phase.APPROACH
var _frame := 0
var _phase_frames := 0
var _beat_left := 0.0
var _numbers_seen: Array[String] = []
var _defeated := false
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
		_samurai.defeated.connect(func() -> void: _defeated = true)
		_beat_left = _samurai.global_position.x - _samurai.tuning.patrol_distance
	_frame += 1
	_phase_frames += 1
	if _frame > MAX_FRAMES:
		_fail("timed out in phase %s at x=%.0f" % [Phase.keys()[_phase], _level.player.global_position.x])
		return true
	match _phase:
		Phase.APPROACH:
			_approach()
		Phase.WAIT:
			_wait_for_his_back()
		Phase.CLIMB:
			_climb()
		Phase.CREEP:
			_creep_up()
		Phase.SLASH:
			_watch_the_slash()
	return false


func _approach() -> void:
	var player := _level.player
	if player.global_position.x >= HIDE_AT_X and player.is_on_floor() and player.standing_on() == _level.get_node("GroundC"):
		_release_moves()
		_enter(Phase.WAIT)
		return
	_bot.step()


func _wait_for_his_back() -> void:
	if not _samurai.is_unaware():
		_fail("the samurai noticed Hopmaru hiding behind the step block")
		return
	var walking_away: bool = not (_samurai.get_node("Sprite") as AnimatedSprite2D).flip_h
	var into_beat := _samurai.global_position.x - _beat_left
	if walking_away and into_beat >= BEAT_INTO and into_beat <= BEAT_INTO + BEAT_WINDOW:
		RouteBot.send(&"move_right", true)
		RouteBot.send(&"jump", true)
		_enter(Phase.CLIMB)


func _climb() -> void:
	if _phase_frames == CLIMB_HOLD_FRAMES:
		RouteBot.send(&"jump", false)
	var player := _level.player
	if player.global_position.x >= DROP_AT_X:
		RouteBot.send(&"move_right", false)
	if player.is_on_floor() and player.standing_on() == _level.get_node("GroundC") and player.global_position.x > 2040.0:
		RouteBot.send(&"move_right", true)
		_enter(Phase.CREEP)


func _creep_up() -> void:
	if not _samurai.is_unaware():
		_fail("the samurai noticed Hopmaru creeping up behind him (player x=%.0f, samurai x=%.0f)"
			% [_level.player.global_position.x, _samurai.global_position.x])
		return
	if _samurai.global_position.x - _level.player.global_position.x <= SLASH_GAP:
		_release_moves()
		RouteBot.send(&"slash", true)
		_enter(Phase.SLASH)


func _watch_the_slash() -> void:
	if _phase_frames == 2:
		RouteBot.send(&"slash", false)
	for number in root.get_tree().get_nodes_in_group("damage_numbers"):
		var text: String = (number as Label).text
		if text not in _numbers_seen:
			_numbers_seen.append(text)
	if _defeated and "4!!" in _numbers_seen:
		print("E2E PASS: crept up behind the gate samurai unnoticed; one slash was a 4!! sneak attack that felled him")
		_finished = true
		quit(0)
	elif _phase_frames > HIT_FRAMES:
		_fail("the sneak slash didn't fell him (defeated=%s, numbers %s, hp %d)"
			% [_defeated, _numbers_seen, _samurai.health.hp])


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
