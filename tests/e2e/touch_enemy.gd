# ABOUTME: End-to-end test for touching enemies: RouteBot runs at the archer without attacking and presses against it;
# ABOUTME: the archer must block him, and touching it must never cost a heart. Run headless like the other e2e scripts.
extends SceneTree

const RouteBot := preload("res://tests/e2e/route_bot.gd")
const MAX_FRAMES := 1200
## RouteBot drives until Hopmaru is this close to the archer; then he just holds Right into it.
const HOLD_FROM := 120.0
## Centers this close mean Hopmaru is pressed against the archer (half widths plus a little).
const TOUCH_GAP := 36.0
## Frames he must spend pressed against the archer.
const TOUCH_FRAMES := 60

var _level: Level
var _archer: Enemy
var _bot: RouteBot
var _frame := 0
var _touch_frames := 0
var _hearts_lost := 0
var _holding := false
var _finished := false


func _initialize() -> void:
	# Clearing a level saves progress: keep it out of the player's save file.
	(root.get_node("Progress") as ProgressStore).use_file("user://e2e_progress.cfg", true)
	_level = load("res://scenes/main.tscn").instantiate()
	# The archer keeps its bow put away, so touching it is the only way he could cost a heart. Tuning is swapped
	# before the level enters the tree, because the enemy's brain keeps the tuning it starts with.
	var archer: Enemy = _level.get_node("ArcherGroundB")
	archer.tuning = archer.tuning.duplicate()
	archer.tuning.attack_range = -1.0
	root.add_child(_level)
	_level.respawned.connect(func() -> void: _fail("player fell at frame %d" % _frame))
	_level.restarted.connect(func(_fresh: Level) -> void: _fail("lost the run at frame %d" % _frame))
	_bot = RouteBot.new(_level)
	_bot.fights = false


## The player's @onready vars and the enemies' groups are only ready on the first frame.
func _watch() -> void:
	_archer = _level.get_node("ArcherGroundB")
	_level.player.health_changed.connect(_on_health_changed)


func _physics_process(_delta: float) -> bool:
	if _finished:
		return true
	if _frame == 0:
		_watch()
	_frame += 1
	if _frame > MAX_FRAMES:
		_fail("timed out at x=%.0f (pressed against the archer %d frames)" % [_level.player.global_position.x,
			_touch_frames])
		return true
	var gap := _archer.global_position.x - _level.player.global_position.x
	if not _holding:
		if gap <= HOLD_FROM:
			_holding = true
			RouteBot.send(&"move_right", true)
		else:
			_bot.step()
		return false
	if _hearts_lost > 0:
		_fail("touching the archer cost %d heart(s)" % _hearts_lost)
	elif gap < 0.0:
		_fail("Hopmaru went through the archer (gap %.0f)" % gap)
	elif gap <= TOUCH_GAP:
		_touch_frames += 1
		if _touch_frames >= TOUCH_FRAMES:
			_finish()
	return false


func _on_health_changed(hp: int, max_hp: int) -> void:
	if hp < max_hp:
		_hearts_lost += 1


func _finish() -> void:
	var player := _level.player
	print("E2E PASS: Hopmaru pressed against the archer for %d frames, blocked and unhurt (hp %d/%d)" % [
		_touch_frames, player.health.hp, player.health.max_hp])
	RouteBot.send(&"move_right", false)
	_finished = true
	quit(0)


func _fail(reason: String) -> void:
	printerr("E2E FAIL: " + reason)
	_finished = true
	quit(1)
