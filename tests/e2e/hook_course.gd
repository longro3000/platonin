# ABOUTME: End-to-end test of the route bot's Hook: on a fixture course it swings over two pits (a ring, then a ring and a tree),
# ABOUTME: drops from a canopy on a monk, and breaks a guarded monk's guard, with real key presses, to the goal.
extends SceneTree

const RouteBot := preload("res://tests/e2e/route_bot.gd")
const COURSE_PATH := "res://tests/e2e/fixtures/hook_course.tscn"
const E2E_SAVE := "user://e2e_progress.cfg"
const MAX_FRAMES := 2400
## Hooks that swing from a ring or tree branch, then hooks that pull him to a foe: the course needs at least this many.
const MIN_SWINGS := 3
const MIN_PULLS := 2
## The drop's pull must start at least this far above the monk it falls on.
const MIN_DROP_HEIGHT := 60.0

var _progress: ProgressStore
var _level: Level
var _bot: RouteBot
var _frame := 0
var _swings := 0
## Where Hopmaru was above the yard monk (his y minus the monk's) at each pull, in order.
var _pull_heights: Array[float] = []
## The yard monk's y, the one the first pull drops on, and how many monks the course starts with and have fallen.
var _yard_y := 0.0
var _monk_count := 0
var _defeated := 0
var _finished := false


func _initialize() -> void:
	_progress = root.get_node("Progress")
	_progress.use_file(E2E_SAVE, true)
	_progress.learn_skill(&"hook")
	_level = load(COURSE_PATH).instantiate()
	root.add_child(_level)
	current_scene = _level
	_bot = RouteBot.new(_level)
	_level.restarted.connect(func(_fresh: Level) -> void: _fail("lost the run at frame %d" % _frame))
	_level.respawned.connect(func() -> void: _fail("fell at x=%.0f, frame %d" % [_level.player.global_position.x, _frame]))
	_level.completed.connect(_on_completed)


func _physics_process(_delta: float) -> bool:
	if _finished:
		return true
	_frame += 1
	if _frame == 1:
		_watch()
	if _frame > MAX_FRAMES:
		_fail("timed out at x=%.0f" % _level.player.global_position.x)
		return true
	_bot.step()
	return false


## Nodes added in _initialize aren't all ready then, so the level's foes and the player are watched on the first frame.
func _watch() -> void:
	_yard_y = _level.get_node("MonkYard").global_position.y
	for foe in get_nodes_in_group("enemies"):
		_monk_count += 1
		(foe as TempleMonk).defeated.connect(func() -> void: _defeated += 1)
	var player := _level.player
	player.hooked.connect(func() -> void:
		if player.is_swinging():
			_swings += 1
		else:
			_pull_heights.append(player.global_position.y - _yard_y))


func _on_completed() -> void:
	if _monk_count != 2 or _defeated != _monk_count:
		_fail("reached the goal with %d of %d monks defeated" % [_defeated, _monk_count])
		return
	if _swings < MIN_SWINGS or _pull_heights.size() < MIN_PULLS:
		_fail("expected %d swings and %d pulls, saw %d and %d" % [MIN_SWINGS, MIN_PULLS, _swings, _pull_heights.size()])
		return
	if _pull_heights[0] > -MIN_DROP_HEIGHT:
		_fail("the first pull should be a drop from the canopy, but started %.0fpx above the monk" % -_pull_heights[0])
		return
	print("E2E PASS: hooked across two pits, dropped on a monk from a tree, broke a monk's guard (frame %d)" % _frame)
	_progress.clear()
	_finished = true
	quit(0)


func _fail(reason: String) -> void:
	if _finished:
		return
	printerr("E2E FAIL: " + reason)
	_progress.clear()
	_finished = true
	quit(1)
