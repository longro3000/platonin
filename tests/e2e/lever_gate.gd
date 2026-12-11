# ABOUTME: End-to-end test of levers and iron gates on the lever course, with real keys: J at a lever whose gate is in view
# ABOUTME: raises it with no hold and Hopmaru walks through; J at a lever with a far gate holds the level for the pan.
extends SceneTree

const COURSE_PATH := "res://tests/e2e/fixtures/lever_course.tscn"
const E2E_SAVE := "user://e2e_progress.cfg"
const MAX_FRAMES := 1800
## How close to a lever (its x minus his) he stops walking to slash it.
const SLASH_FROM := 40.0
## Frames to let him come to a stop before slashing.
const SETTLE_FRAMES := 12
## How far past the near gate counts as through it.
const PAST_GATE := 40.0

enum Step { TO_NEAR_LEVER, SLASH_NEAR, THROUGH_NEAR_GATE, TO_FAR_LEVER, SLASH_FAR, HOLDING }

var _progress: ProgressStore
var _level: Level
var _frame := 0
var _step := Step.TO_NEAR_LEVER
## Frames spent in the current step.
var _in_step := 0
var _held_frames := 0
var _finished := false


func _initialize() -> void:
	_progress = root.get_node("Progress")
	_progress.use_file(E2E_SAVE, true)
	_level = load(COURSE_PATH).instantiate()
	root.add_child(_level)
	current_scene = _level
	_level.restarted.connect(func(_fresh: Level) -> void: _fail("lost the run at frame %d" % _frame))
	_level.respawned.connect(func() -> void: _fail("fell at frame %d" % _frame))


func _physics_process(_delta: float) -> bool:
	if _finished:
		return true
	_frame += 1
	_in_step += 1
	if _frame > MAX_FRAMES:
		_fail("timed out in step %s at x=%.0f" % [Step.keys()[_step], _x()])
		return true
	match _step:
		Step.TO_NEAR_LEVER:
			_walk_to(_node("LeverNear").global_position.x - SLASH_FROM, Step.SLASH_NEAR)
		Step.SLASH_NEAR:
			_slash_when_settled()
			if _in_step > SETTLE_FRAMES + 4:
				if not (_node("LeverNear") as Lever).is_pulled():
					_fail("J beside the near lever should pull it")
				elif _level.is_holding():
					_fail("a gate in view should open with no hold")
				elif (_node("GateNear") as IronGate).is_open():
					_go(Step.THROUGH_NEAR_GATE)
		Step.THROUGH_NEAR_GATE:
			if _level.is_holding():
				_fail("a gate in view should open with no hold")
			_walk_to(_node("GateNear").global_position.x + PAST_GATE, Step.TO_FAR_LEVER)
		Step.TO_FAR_LEVER:
			_walk_to(_node("LeverFar").global_position.x - SLASH_FROM, Step.SLASH_FAR)
		Step.SLASH_FAR:
			_slash_when_settled()
			if _level.is_holding():
				_go(Step.HOLDING)
			elif _in_step > SETTLE_FRAMES + 10:
				_fail("J at the far lever should hold the level while the camera pans to its gate")
		Step.HOLDING:
			if _level.is_holding():
				_held_frames += 1
			elif not (_node("GateFar") as IronGate).is_open():
				_fail("the far gate should be open once the hold ends")
			else:
				print("E2E PASS: lever and iron gate (walked through the near gate; the far gate held the level %d frames)"
					% _held_frames)
				_finish(0)
	return false


func _node(path: String) -> Node2D:
	return _level.get_node(path)


func _x() -> float:
	return _level.player.global_position.x


## Holds D until he is past x, then lets go and moves on to the next step.
func _walk_to(x: float, next: Step) -> void:
	if _x() < x:
		_press(KEY_D, true)
		return
	_press(KEY_D, false)
	_go(next)


## Once he has stood still a moment, taps J.
func _slash_when_settled() -> void:
	if _in_step == SETTLE_FRAMES:
		_press(KEY_J, true)
	elif _in_step == SETTLE_FRAMES + 2:
		_press(KEY_J, false)


func _go(next: Step) -> void:
	_step = next
	_in_step = 0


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
