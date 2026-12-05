# ABOUTME: End-to-end test for the dive strike in the real level with real keys: before it is learned Down + C in the air
# ABOUTME: spins; once learned, S + C in the air plunges straight down onto a training dummy and bursts on landing.
extends SceneTree

const MAX_FRAMES := 400
const E2E_SAVE := "user://e2e_progress.cfg"

var _progress: ProgressStore
var _level: Level
var _frame := 0
var _spins := 0
var _dives := 0
var _landings := 0
var _dummy_hits := 0
## Fastest fall seen during the plunge.
var _plunge_speed := 0.0
var _dummy: Node2D
var _finished := false


func _initialize() -> void:
	_progress = root.get_node("Progress")
	_progress.use_file(E2E_SAVE, true)
	_level = load("res://scenes/main.tscn").instantiate()
	root.add_child(_level)


func _physics_process(_delta: float) -> bool:
	if _finished:
		return true
	_frame += 1
	var player := _level.player
	if _frame == 1:
		player.spin_slashed.connect(func() -> void: _spins += 1)
		player.dive_struck.connect(func() -> void: _dives += 1)
		player.dive_landed.connect(func() -> void: _landings += 1)
		_dummy = _level.get_node("DummySlashTarget")
		_dummy.hit.connect(func(_damage: int) -> void: _dummy_hits += 1)
	if _dives > 0 and _landings == 0:
		_plunge_speed = maxf(_plunge_speed, player.velocity.y)
	match _frame:
		10:
			_press(KEY_SPACE, true)
		20:
			_press(KEY_SPACE, false)
			_press(KEY_DOWN, true)
			_press(KEY_C, true)
		22:
			_press(KEY_C, false)
			_press(KEY_DOWN, false)
			if _spins != 1 or _dives != 0:
				_fail("before it is learned, Down + C in the air should spin (spins %d, dives %d)" % [_spins, _dives])
		80:
			if not player.is_on_floor():
				_fail("Hopmaru should have landed after the spin")
				return false
			player.learn_skill(&"dive_strike")
			# Stand right where the dummy is, so the plunge comes down on it.
			player.respawn_at(Vector2(_dummy.global_position.x, player.global_position.y))
		90:
			_press(KEY_SPACE, true)
		104:
			_press(KEY_SPACE, false)
			_press(KEY_S, true)
			_press(KEY_C, true)
		106:
			_press(KEY_C, false)
			_press(KEY_S, false)
			if _dives != 1:
				_fail("once learned, S + C in the air should dive strike (dives %d)" % _dives)
		150:
			if not is_equal_approx(_plunge_speed, player.combat.dive_strike_speed):
				_fail("the plunge should go straight down at full speed, saw %.0f" % _plunge_speed)
			elif _landings != 1:
				_fail("the plunge should land (landings %d)" % _landings)
			elif _dummy_hits < 1:
				_fail("the plunge should strike the dummy beneath it")
			elif not player.is_on_floor():
				_fail("Hopmaru should stand on the ground after the plunge")
			else:
				print("E2E PASS: Down + C spun before the skill; once learned S + C plunged onto the dummy (%d hit) and landed" % _dummy_hits)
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
