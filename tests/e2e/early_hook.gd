# ABOUTME: End-to-end test that a chapter 4 chained swing forgives an early I, with real keys: I pressed 0.2s before the
# ABOUTME: near point is in reach catches it, I pressed mid-swing before the far one is in reach catches that, and he lands.
# Pick the swing with `-- 4-1` (the default), `-- 4-2-rings`, `-- 4-2-tree` or `-- 4-3-cave`; each run starts running
# at the gap.
extends SceneTree

const E2E_SAVE := "user://e2e_progress.cfg"
const MAX_FRAMES := 900
## Each chained swing: its level, where the run up to the gap starts (on the takeoff floor, far enough back to reach
## full speed), the near and far hook points, and the floor across the gap.
const CASES := {
	"4-1": {"level": "res://scenes/levels/level_4_1.tscn", "start": Vector2(1880, 684), "takeoff": "Terrace",
		"near": "TreeNear/HookPoint", "far": "TreeFar/HookPoint", "land": "FloorB"},
	"4-2-rings": {"level": "res://scenes/levels/level_4_2.tscn", "start": Vector2(2720, 504), "takeoff": "DeckA2",
		"near": "RingA1", "far": "RingA2", "land": "VerandaB"},
	"4-2-tree": {"level": "res://scenes/levels/level_4_2.tscn", "start": Vector2(4000, 644), "takeoff": "DeckB2",
		"near": "TreeB/HookPoint", "far": "RingC", "land": "DeckC"},
	"4-3-cave": {"level": "res://scenes/levels/level_4_3.tscn", "start": Vector2(3500, 1024), "takeoff": "CaveA",
		"near": "RingCaveA", "far": "RingCaveB", "land": "CaveB"},
}
## How early the I press comes: this long (at full run) before the near point is in reach.
const EARLY := 0.2
## Degrees past straight down at which Space lets go of the far point.
const RELEASE_DEGREES := 35.0

var _progress: ProgressStore
var _case_name := "4-1"
var _case: Dictionary
var _level: Level
var _near: HookRing
var _far: HookRing
var _frame := 0
var _started := false
## Where the near point first comes into the Hook's reach and cone for a Hopmaru running along the takeoff floor.
var _catch_x := 0.0
## The frame of each I press (0 before it), and of each catch.
var _near_press := 0
var _near_caught := 0
var _far_press := 0
var _far_caught := 0
var _let_go := false
## Keys pressed this frame, let go of on the next.
var _tapped: Array[Key] = []
var _finished := false


func _initialize() -> void:
	_progress = root.get_node("Progress")
	_progress.use_file(E2E_SAVE, true)
	_progress.learn_skill(&"hook")
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_case_name = args[0]
	if not CASES.has(_case_name):
		_fail("no early hook case %s (cases: %s)" % [_case_name, CASES.keys()])
		return
	_case = CASES[_case_name]
	if not ResourceLoader.exists(_case.level):
		_fail("%s is not built" % _case.level)
		return
	_level = load(_case.level).instantiate()
	root.add_child(_level)
	current_scene = _level


func _physics_process(_delta: float) -> bool:
	if _finished:
		return true
	_frame += 1
	if _frame > MAX_FRAMES:
		_fail("timed out at %s" % _level.player.global_position.round())
		return true
	var player := _level.player
	if not _started:
		if player.controls_enabled:
			_start()
		return false
	_release_taps()
	if player.global_position.y > _level.kill_y - 40.0:
		_fail("fell into the gap at x=%.0f" % player.global_position.x)
	elif _near_press == 0:
		_press_early_for_the_near_point()
	elif _near_caught == 0:
		_check_caught(_near, "near")
	elif _far_press == 0:
		_press_early_for_the_far_point()
	elif _far_caught == 0:
		_check_caught(_far, "far")
	elif not _let_go:
		_let_go_past_the_release_angle()
	elif player.is_on_floor():
		_check_landing()
	return false


## Clears the way (only the swing is under test), sets Hopmaru back on the takeoff floor and works out where the near
## point comes into reach of a plain I (aimed the way he runs, right) from the floor's top.
func _start() -> void:
	_started = true
	for foe in get_nodes_in_group("enemies"):
		foe.queue_free()
	_near = _level.get_node(_case.near)
	_far = _level.get_node(_case.far)
	var start: Vector2 = _case.start
	_level.player.respawn_at(start)
	var takeoff := (_level.get_node(_case.takeoff) as Platform).world_rect()
	_catch_x = INF
	var x := start.x
	while x <= takeoff.end.x:
		if _in_reach(Vector2(x, start.y), _near):
			_catch_x = x
			break
		x += 1.0
	if _catch_x == INF:
		_fail("the near point is never in reach from %s" % _case.takeoff)
		return
	_press(KEY_D, true)


func _press_early_for_the_near_point() -> void:
	var player := _level.player
	if player.global_position.x < _catch_x - player.tuning.run_speed * EARLY:
		return
	if not player.is_on_floor() or absf(player.velocity.x - player.tuning.run_speed) > 1.0:
		_fail("not running flat out on %s when I was pressed (velocity %s)" % [_case.takeoff, player.velocity])
		return
	if _in_reach(player.global_position, _near):
		_fail("the near point was already in reach at x=%.0f" % player.global_position.x)
		return
	_tap(KEY_I)
	_near_press = _frame


## While swinging on the near point, just past the bottom of the swing, I is pressed before the far point is in reach.
func _press_early_for_the_far_point() -> void:
	var player := _level.player
	if player.hooked_ring() != _near or player.global_position.x <= _near.anchor().x:
		return
	if _in_reach(player.global_position, _far):
		_fail("the far point was already in reach at x=%.0f" % player.global_position.x)
		return
	_tap(KEY_I)
	_far_press = _frame


## The ring must be caught within the Hook's catch window of the press.
func _check_caught(ring: HookRing, which: String) -> void:
	var player := _level.player
	var pressed := _near_press if ring == _near else _far_press
	var window := ceili(player.tuning.hook_catch_window * 60.0) + 1
	if player.is_swinging() and player.hooked_ring() == ring:
		if ring == _near:
			_near_caught = _frame
		else:
			_far_caught = _frame
		return
	if _frame - pressed > window:
		_fail("the %s point was not caught within %d frames of an early I" % [which, window])


func _let_go_past_the_release_angle() -> void:
	var player := _level.player
	if not player.is_swinging():
		_fail("the far swing ended before letting go, at %s" % player.global_position.round())
		return
	var offset := player.global_position - _far.anchor()
	if rad_to_deg(atan2(offset.x, offset.y)) >= RELEASE_DEGREES and player.velocity.x > 0.0:
		_tap(KEY_SPACE)
		_let_go = true


func _check_landing() -> void:
	var under := _level.player.standing_on()
	if under != _level.get_node(_case.land):
		_fail("landed on %s, not across the gap on %s" % [under.name if under else "nothing", _case.land])
		return
	print("E2E PASS: %s, across the gap past %s from early presses: I %d frames before the near point was in reach caught it %d frames later, I mid-swing caught the far point %d frames later, landed on %s" % [
		_case_name, _case.takeoff, roundi(EARLY * 60.0), _near_caught - _near_press, _far_caught - _far_press, _case.land])
	_finish(0)


## True when an I aimed the way Hopmaru runs (right) from `from` would catch the ring: in reach, inside the cone.
func _in_reach(from: Vector2, ring: HookRing) -> bool:
	var tuning := _level.player.tuning
	var points: Array[Vector2] = [ring.anchor()]
	return HookAim.pick(from, Vector2.RIGHT, points, tuning.hook_reach, tuning.hook_cone_degrees) == 0


## Presses a key for one frame.
func _tap(key: Key) -> void:
	_press(key, true)
	_tapped.append(key)


func _release_taps() -> void:
	for key in _tapped:
		_press(key, false)
	_tapped.clear()


func _press(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


func _fail(reason: String) -> void:
	if _finished:
		return
	printerr("E2E FAIL: " + reason)
	_finish(1)


func _finish(code: int) -> void:
	_finished = true
	_progress.clear()
	quit(code)
