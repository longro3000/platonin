# ABOUTME: End-to-end test for the spear charge in the real level with real keys: before the Gate Warden is beaten Z then
# ABOUTME: C dash slashes; with the skill saved, Z then C on the ground runs the spear through the training dummies.
extends SceneTree

const MAX_FRAMES := 400
const E2E_SAVE := "user://e2e_progress.cfg"

var _progress: ProgressStore
var _level: Level
var _frame := 0
var _charges := 0
var _dash_slashes := 0
var _dummies_hit := {}
var _finished := false


func _initialize() -> void:
	_progress = root.get_node("Progress")
	_progress.use_file(E2E_SAVE, true)
	_progress.learn_skill(&"spear_charge")
	_level = load("res://scenes/main.tscn").instantiate()
	root.add_child(_level)


func _physics_process(_delta: float) -> bool:
	if _finished:
		return true
	_frame += 1
	var player := _level.player
	if _frame == 1:
		player.spear_charged.connect(func() -> void: _charges += 1)
		player.dash_slashed.connect(func() -> void: _dash_slashes += 1)
		for dummy in _dummies():
			dummy.hit.connect(func(_damage: int) -> void: _dummies_hit[dummy.name] = true)
		# Line up just left of the first dummy: the run passes it and the spear reaches the second one.
		player.respawn_at(Vector2(_dummies()[0].global_position.x - 50.0, player.global_position.y))
	match _frame:
		10:
			if not player.knows_skill(&"spear_charge"):
				_fail("a saved spear charge should come with the level")
		20:
			_press(KEY_Z, true)
		22:
			_press(KEY_Z, false)
			_press(KEY_C, true)
		24:
			_press(KEY_C, false)
			if _charges != 1 or _dash_slashes != 0:
				_fail("Z then C on the ground should spear charge (charges %d, dash slashes %d)" % [_charges, _dash_slashes])
			elif not player.get_node("AttackPivot/SpearThrust").visible:
				_fail("the spear should show during the charge")
		90:
			if _dummies_hit.size() < 2:
				_fail("the charge should run through both dummies, hit %d" % _dummies_hit.size())
			elif player.global_position.x < _dummies()[0].global_position.x + 40.0:
				_fail("Hopmaru should run on past the first dummy")
			else:
				# In the air it stays a dash slash.
				_press(KEY_SPACE, true)
		100:
			# Past the dash jump window (Z within 0.1s of jumping would be a dash jump), so Z is an air dash.
			_press(KEY_SPACE, false)
			_press(KEY_Z, true)
		102:
			_press(KEY_Z, false)
			_press(KEY_C, true)
		104:
			_press(KEY_C, false)
			if _dash_slashes != 1 or _charges != 1:
				_fail("Z then C in the air should dash slash (charges %d, dash slashes %d)" % [_charges, _dash_slashes])
			else:
				print("E2E PASS: Z then C spear charged through both dummies on the ground and dash slashed in the air")
				_finish(0)
	if _frame > MAX_FRAMES and not _finished:
		_fail("timed out")
	return false


## The two training dummies standing on the ground, left to right, kept from the first frame (a destroyed one fades).
var _dummy_nodes: Array[Node2D] = []


func _dummies() -> Array[Node2D]:
	if _dummy_nodes.is_empty():
		_dummy_nodes = [_level.get_node("DummyThrowTarget"), _level.get_node("DummySlashTarget")]
	return _dummy_nodes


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
