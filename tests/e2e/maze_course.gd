# ABOUTME: End-to-end test of the route bot in a grid-drawn maze, with real key presses: it heads left, right and left again,
# ABOUTME: through crates, a rope ninja, levers and their gates, a drop, a wall-jump climb, a breakable wall and a guard pack.
extends SceneTree

const RouteBot := preload("res://tests/e2e/route_bot.gd")
const COURSE_PATH := "res://tests/e2e/fixtures/maze_course.tscn"
const E2E_SAVE := "user://e2e_progress.cfg"
const MAX_FRAMES := 4000
## Hearts Hopmaru must still have at the goal, of 5.
const MIN_HEARTS := 3
## Every skill a player has by the prison: the bosses of chapters 1 to 3 teach them.
const SKILLS: Array[StringName] = [&"spear_charge", &"dive_strike", &"hook"]
## The top band's floor, and the middle band's (the one the wall-jump shaft climbs to).
const TOP_FLOOR := "Rock4"
const MIDDLE_FLOOR := "Rock7"

var _progress: ProgressStore
var _level: Level
var _bot: RouteBot
var _frame := 0
var _finished := false
## Every foe on the course (felled ones are freed), and how many of them were prison guards.
var _foes: Array[Enemy] = []
var _guard_count := 0
## Where Hopmaru was (his x minus the thing's) when the crate and the breakable wall broke: positive is from the right.
var _crate_side := 0.0
var _wall_side := 0.0
## Actions the bot may hold or tap.
const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"slash", &"throw",
	&"dash", &"hook"]

## Frames the level held for the far gate's pan; whether Hopmaru moved while the level was frozen (it freezes at the end
## of the frame the lever is pulled in); and whether the bot pressed or let go of any key during the hold.
var _held_frames := 0
var _moved_in_hold := false
var _keys_changed_in_hold := false
var _last_position := Vector2.INF
var _last_keys := []
## The order in which he first stood on each band's floor.
var _floors_reached: Array[String] = []


func _initialize() -> void:
	_progress = root.get_node("Progress")
	_progress.use_file(E2E_SAVE, true)
	for skill in SKILLS:
		_progress.learn_skill(skill)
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
		_fail("timed out at %s (floors reached: %s)" % [_level.player.global_position, _floors_reached])
		return true
	_track()
	_bot.step()
	_track_keys()
	return false


## Nodes added in _initialize aren't all ready then, so the course is watched from the first frame.
func _watch() -> void:
	for foe in get_nodes_in_group("enemies"):
		_foes.append(foe as Enemy)
		if foe is PrisonGuard:
			_guard_count += 1
	var crate: Breakable = _level.get_node("Crate1")
	crate.broken.connect(func() -> void: _crate_side = _level.player.global_position.x - crate.global_position.x)
	var wall: BreakableWall = _level.get_node("Wall1")
	wall.broken.connect(func() -> void: _wall_side = _level.player.global_position.x - wall.global_position.x)


func _track() -> void:
	var player := _level.player
	var frozen := _level.process_mode == Node.PROCESS_MODE_DISABLED
	if frozen and _last_position != Vector2.INF and player.global_position != _last_position:
		_moved_in_hold = true
	_last_position = player.global_position if frozen else Vector2.INF
	var under := player.standing_on() if player.is_on_floor() else null
	if under and not _floors_reached.has(String(under.name)):
		_floors_reached.append(String(under.name))


## The keys held after the bot's step; once the hold is running, they must stay as they were.
func _track_keys() -> void:
	if not _level.is_holding():
		_last_keys = []
		return
	_held_frames += 1
	var keys := ACTIONS.filter(func(action: StringName) -> bool: return Input.is_action_pressed(action))
	if _held_frames > 1 and keys != _last_keys:
		_keys_changed_in_hold = true
	_last_keys = keys


func _on_completed() -> void:
	var problem := _problem()
	if problem != "":
		_fail(problem)
		return
	var player := _level.player
	print("E2E PASS: maze course - left past a lever (held %d frames for its far gate), a crate and a rope ninja, down the"
		% _held_frames + " shaft, right through a lever's gate, up the wall-jump shaft, left through a breakable wall and"
		+ " a guard pack to the goal; hearts %d/%d (frame %d)" % [player.health.hp, player.health.max_hp, _frame])
	_progress.clear()
	_finished = true
	quit(0)


## What is wrong with the run that reached the goal, or "" when nothing is.
func _problem() -> String:
	var player := _level.player
	# Untyped: a felled foe is freed, and a freed object can't be passed as an Enemy.
	var standing := _foes.filter(func(foe: Variant) -> bool: return is_instance_valid(foe) and not foe.health.is_dead())
	if not standing.is_empty():
		return "reached the goal with foes standing: %s" % [standing.map(func(foe: Enemy) -> String: return foe.name)]
	if _guard_count != 3 or _foes.size() != 4:
		return "the course should hold one pack of three guards and a rope ninja, not %d foes" % _foes.size()
	if _crate_side <= 0.0:
		return "the crate should be smashed heading left, from its right (side %.0f)" % _crate_side
	if _wall_side <= 0.0:
		return "the breakable wall should be broken heading left, from its right (side %.0f)" % _wall_side
	for pair in [["Lever1", "Gate1"], ["Lever2", "Gate2"]]:
		if not (_level.get_node(pair[0]) as Lever).is_pulled() or not (_level.get_node(pair[1]) as IronGate).is_open():
			return "%s should be pulled and %s open" % pair
	if _held_frames == 0:
		return "the far gate's lever should hold the level for the pan"
	if _moved_in_hold:
		return "Hopmaru moved while the level was frozen for the pan"
	if _keys_changed_in_hold:
		return "the bot pressed or let go of keys while the level held still"
	var top := _floors_reached.find(TOP_FLOOR)
	var middle := _floors_reached.find(MIDDLE_FLOOR)
	if top < 0 or middle < top:
		return "he should start on the top band and climb to the middle one later: %s" % [_floors_reached]
	if player.health.hp < MIN_HEARTS:
		return "reached the goal with %d of %d hearts, fewer than %d" % [player.health.hp, player.health.max_hp, MIN_HEARTS]
	return ""


func _fail(reason: String) -> void:
	if _finished:
		return
	printerr("E2E FAIL: " + reason)
	_progress.clear()
	_finished = true
	quit(1)
