# ABOUTME: End-to-end test for the attack keys: boots the real level and presses the physical X and C keys;
# ABOUTME: X must throw a shuriken and C must swing the katana. Run headless like the other e2e scripts.
extends SceneTree

const MAX_FRAMES := 120

var _level: Level
var _frame := 0
var _finished := false


func _initialize() -> void:
	_level = load("res://scenes/main.tscn").instantiate()
	root.add_child(_level)


func _physics_process(_delta: float) -> bool:
	if _finished:
		return true
	_frame += 1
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
			else:
				print("E2E PASS: X threw a shuriken and C swung the katana")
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
	printerr("E2E FAIL: " + reason)
	_finished = true
	quit(1)
