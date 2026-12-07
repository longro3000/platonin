# ABOUTME: End-to-end test for the camera's ledge peek: RouteBot plays 2-1 over the roofs down to the street, stops near
# ABOUTME: its end over the cellar, and the camera must ease down until the cellar floor below is in view.
extends SceneTree

const RouteBot := preload("res://tests/e2e/route_bot.gd")
const LEVEL_PATH := "res://scenes/levels/level_2_1.tscn"
const MAX_FRAMES := 2400
## Stop on StreetB (x 1800..2150) this close to its end; the cellar floor lies 320px below at y 1080.
const STOP_AT_X := 2090.0
const CELLAR_TOP := 1080.0
## Frames to stand still while the camera waits out its dwell, then eases down.
const SETTLE_FRAMES := 180
## The cellar floor must end up at least this far inside the view's bottom edge.
const IN_VIEW := 24.0

var _level: Level
var _bot: RouteBot
var _frame := 0
var _stopped_at := -1
var _finished := false


func _initialize() -> void:
	# Clearing a level saves progress: keep it out of the player's save file.
	(root.get_node("Progress") as ProgressStore).use_file("user://e2e_progress.cfg", true)
	_level = load(LEVEL_PATH).instantiate()
	root.add_child(_level)
	_level.respawned.connect(func() -> void: _fail("player fell at frame %d" % _frame))
	_level.restarted.connect(func(_fresh: Level) -> void: _fail("lost the run at frame %d" % _frame))
	_bot = RouteBot.new(_level)


func _physics_process(_delta: float) -> bool:
	if _finished:
		return true
	_frame += 1
	if _frame > MAX_FRAMES:
		_fail("timed out at x=%.0f" % _level.player.global_position.x)
		return true
	var player := _level.player
	if _stopped_at < 0:
		if player.is_on_floor() and player.standing_on() == _level.get_node("StreetB") \
				and player.global_position.x >= STOP_AT_X:
			RouteBot.send(&"move_right", false)
			RouteBot.send(&"move_left", false)
			_stopped_at = _frame
		else:
			_bot.step()
		return false
	if _frame - _stopped_at < SETTLE_FRAMES:
		return false
	var camera: ShakeCamera = player.get_node("Camera2D")
	var view_bottom := camera.get_screen_center_position().y + camera.get_viewport_rect().size.y / camera.zoom.y / 2.0
	if view_bottom < CELLAR_TOP + IN_VIEW:
		_fail("the cellar floor (y %.0f) is out of view: the view ends at y %.0f (peek %.0f)" % [
			CELLAR_TOP, view_bottom, camera.peek_offset])
		return true
	print("E2E PASS: at the street's end the camera peeked %.0fpx down; the cellar floor is in view (view ends at y %.0f)"
		% [camera.peek_offset, view_bottom])
	_finished = true
	quit(0)
	return false


func _fail(reason: String) -> void:
	printerr("E2E FAIL: " + reason)
	_finished = true
	quit(1)
