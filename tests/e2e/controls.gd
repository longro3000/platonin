# ABOUTME: End-to-end test for the action keys in the real level: X throws, C slashes on the ground and spins in the air
# ABOUTME: (after Space), Z dashes, and before the Gate Warden is beaten Z then C is a plain slash (no dash combo).
extends SceneTree

const MAX_FRAMES := 320

var _level: Level
var _frame := 0
var _spins := 0
var _dashes := 0
var _dash_slashes := 0
var _dash_from_x := 0.0
var _finished := false


func _initialize() -> void:
	# Clearing a level saves progress: keep it out of the player's save file.
	(root.get_node("Progress") as ProgressStore).use_file("user://e2e_progress.cfg", true)
	_level = load("res://scenes/main.tscn").instantiate()
	root.add_child(_level)


func _physics_process(_delta: float) -> bool:
	if _finished:
		return true
	_frame += 1
	if _frame == 1:
		_level.player.spin_slashed.connect(func() -> void: _spins += 1)
		_level.player.dashed.connect(func() -> void: _dashes += 1)
		_level.player.dash_slashed.connect(func() -> void: _dash_slashes += 1)
	match _frame:
		20:
			_press(KEY_X, true)
		22:
			_press(KEY_X, false)
		24:
			var stars := get_nodes_in_group("shurikens").size()
			if stars != 1:
				_fail("X should throw one shuriken, found %d" % stars)
		50:
			_press(KEY_C, true)
		52:
			_press(KEY_C, false)
			if not _level.player.get_node("AttackPivot/SlashArc").visible:
				_fail("C should swing the katana")
			elif get_nodes_in_group("shurikens").size() > 1:
				_fail("C threw a shuriken")
			elif _spins != 0:
				_fail("C on the ground spun instead of slashing")
		80:
			_press(KEY_SPACE, true)
		86:
			_press(KEY_C, true)
		88:
			_press(KEY_C, false)
			if _level.player.is_on_floor():
				_fail("expected to be mid-jump")
			elif _spins != 1 or not _level.player.get_node("SpinArc").visible:
				_fail("C in the air should spin the katana (spins: %d)" % _spins)
		100:
			_press(KEY_SPACE, false)
		170:
			if not _level.player.is_on_floor():
				_fail("expected to have landed")
			_press(KEY_C, true)
		172:
			_press(KEY_C, false)
			if _spins != 1 or not _level.player.get_node("AttackPivot/SlashArc").visible:
				_fail("after landing, C should slash forward again (spins: %d)" % _spins)
		200:
			_dash_from_x = _level.player.global_position.x
			_press(KEY_Z, true)
		202:
			_press(KEY_Z, false)
			if _dashes != 1 or not _level.player.is_dashing():
				_fail("Z should dash (dashes: %d)" % _dashes)
		216:
			if _level.player.global_position.x - _dash_from_x < 60.0:
				_fail("the dash only moved %.0fpx" % (_level.player.global_position.x - _dash_from_x))
		250:
			_press(KEY_Z, true)
		252:
			_press(KEY_Z, false)
			_press(KEY_C, true)
		254:
			_press(KEY_C, false)
			if _dash_slashes != 0 or not _level.player.get_node("AttackPivot/SlashArc").visible:
				_fail("before the boss, Z then C should be a plain slash (dash slashes: %d)" % _dash_slashes)
			else:
				print("E2E PASS: X threw, C slashed on the ground and spun in the air, Z dashed, Z then C slashed (no combo yet)")
				_finished = true
				quit(0)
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
	_finished = true
	quit(1)
