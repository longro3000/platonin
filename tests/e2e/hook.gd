# ABOUTME: End-to-end test for the Hook in 3-7 with real keys: before it is learned I does nothing; once learned, W + I
# ABOUTME: catches the shrine ring overhead, Space lets go, and an I pressed just before he falls into reach still catches.
extends SceneTree

const LEVEL_PATH := "res://scenes/levels/level_3_7.tscn"
const E2E_SAVE := "user://e2e_progress.cfg"
const MAX_FRAMES := 600
## Beneath and a little right of the shrine ring, on the clearing floor past the arena.
const STAND_AT := Vector2(2150, 744)
const ROPE_SLACK := 4.0
## Up and left of the shrine ring, just out of the Hook's reach: falling from here brings the ring into reach.
const DROP_AT := Vector2(1870, 330)

var _progress: ProgressStore
var _level: Level
var _ring: HookRing
var _frame := 0
## Frames since the level handed Hopmaru his controls (after its opening); the steps below count these.
var _step := 0
var _hooks := 0
## The step the Hook last caught something on.
var _hooked_step := 0
var _finished := false


func _initialize() -> void:
	_progress = root.get_node("Progress")
	_progress.use_file(E2E_SAVE, true)
	_level = load(LEVEL_PATH).instantiate()
	root.add_child(_level)
	current_scene = _level


func _physics_process(_delta: float) -> bool:
	if _finished:
		return true
	_frame += 1
	var player := _level.player
	if _frame == 1:
		_ring = _level.get_node("RingShrine")
		player.hooked.connect(func() -> void:
			_hooks += 1
			_hooked_step = _step)
		player.respawn_at(STAND_AT)
	if player.controls_enabled:
		_step += 1
	match _step:
		20:
			_press(KEY_I, true)
		22:
			_press(KEY_I, false)
		30:
			if _hooks != 0 or player.is_swinging():
				_fail("before it is learned, I should do nothing (hooks %d)" % _hooks)
				return false
			player.learn_skill(&"hook")
		40:
			_press(KEY_W, true)
			_press(KEY_I, true)
		42:
			_press(KEY_I, false)
			_press(KEY_W, false)
			if not player.is_swinging() or player.hooked_ring() != _ring:
				_fail("once learned, W + I should catch the shrine ring overhead (swinging %s, hooks %d)" % [player.is_swinging(), _hooks])
				return false
		80:
			var rope := player.global_position.distance_to(_ring.anchor())
			if not player.is_swinging():
				_fail("Hopmaru should still be swinging")
				return false
			if absf(rope - player.tuning.hook_rope_length) > ROPE_SLACK:
				_fail("he should swing a rope's length below the ring, saw %.0f" % rope)
				return false
		90:
			_press(KEY_SPACE, true)
		92:
			_press(KEY_SPACE, false)
			if player.is_swinging():
				_fail("Space should let go of the ring")
				return false
			if player.velocity.length() < 1.0:
				_fail("letting go should carry the swing's speed")
				return false
		200:
			if not player.is_on_floor():
				_fail("Hopmaru should land after letting go")
				return false
			_press(KEY_D, true)
		202:
			_press(KEY_D, false)
		210:
			player.respawn_at(DROP_AT)
			if player.global_position.distance_to(_ring.anchor()) <= player.tuning.hook_reach:
				_fail("the drop should start out of the Hook's reach")
				return false
			_press(KEY_I, true)
		212:
			_press(KEY_I, false)
		240:
			if not player.is_swinging() or player.hooked_ring() != _ring:
				_fail("an I pressed just before he fell into reach should catch the shrine ring (swinging %s)" % player.is_swinging())
				return false
			if _hooked_step <= 212:
				_fail("the catch should come after the press, once the ring is in reach (step %d)" % _hooked_step)
				return false
			print("E2E PASS: I did nothing before the skill; once learned W + I swung from the shrine ring, Space let go,"
				+ " and an early I caught the ring once he fell into reach")
			_finish(0)
	if _frame > MAX_FRAMES and not _finished:
		_fail("timed out")
	return false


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
