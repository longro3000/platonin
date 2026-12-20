# ABOUTME: Integration tests for the Xbox-layout pad: the input map bindings, dead zones, and real pad events driving
# ABOUTME: Hopmaru (run, jump, katana, shuriken, dash), resetting, leaving for the map, and stepping the chapter map.
extends GutTest

const MainScene := preload("res://scenes/main.tscn")
const MapScene := preload("res://scenes/chapter_map.tscn")
const CHAPTER_PATH := "res://resources/chapter_1.tres"

## Each action's pad bindings: button indices, then [axis, sign] pairs.
const PAD_BINDINGS := {
	&"jump": {"buttons": [JOY_BUTTON_A], "axes": []},
	&"slash": {"buttons": [JOY_BUTTON_X], "axes": []},
	&"throw": {"buttons": [JOY_BUTTON_Y], "axes": []},
	&"hook": {"buttons": [JOY_BUTTON_B], "axes": []},
	&"dash": {"buttons": [JOY_BUTTON_RIGHT_SHOULDER], "axes": [[JOY_AXIS_TRIGGER_RIGHT, 1.0]]},
	&"map": {"buttons": [JOY_BUTTON_START], "axes": []},
	&"reset": {"buttons": [JOY_BUTTON_BACK], "axes": []},
	&"move_left": {"buttons": [JOY_BUTTON_DPAD_LEFT], "axes": [[JOY_AXIS_LEFT_X, -1.0]]},
	&"move_right": {"buttons": [JOY_BUTTON_DPAD_RIGHT], "axes": [[JOY_AXIS_LEFT_X, 1.0]]},
	&"move_up": {"buttons": [JOY_BUTTON_DPAD_UP], "axes": [[JOY_AXIS_LEFT_Y, -1.0]]},
	&"move_down": {"buttons": [JOY_BUTTON_DPAD_DOWN], "axes": [[JOY_AXIS_LEFT_Y, 1.0]]},
}

var level: Level
var fresh: Level
var map: ChapterMap
var started: Level


func before_each() -> void:
	fresh = null
	map = null
	started = null
	Progress.clear()
	level = MainScene.instantiate()
	add_child_autofree(level)
	await wait_physics_frames(10)


func after_each() -> void:
	for node in get_tree().get_nodes_in_group("shurikens"):
		node.free()
	for node in [fresh, map, started]:
		if is_instance_valid(node):
			node.free()
	_pad_axis(JOY_AXIS_LEFT_X, 0.0)
	_pad_axis(JOY_AXIS_LEFT_Y, 0.0)
	_pad_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	Controls.device = ControlPrompts.Device.KEYBOARD
	Progress.clear()


func _pad_button(index: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _pad_axis(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(index: JoyButton) -> void:
	_pad_button(index, true)
	await wait_physics_frames(2)
	_pad_button(index, false)
	await wait_physics_frames(2)


func _bindings_of(action: StringName) -> Dictionary:
	var buttons := []
	var axes := []
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadButton:
			buttons.append(event.button_index)
		elif event is InputEventJoypadMotion:
			axes.append([event.axis, event.axis_value])
	return {"buttons": buttons, "axes": axes}


func _open_map() -> void:
	map = MapScene.instantiate()
	map.reveal_delay = 0.1
	map.input_grace = 0.0
	add_child_autofree(map)
	map.level_started.connect(func(next: Level) -> void: started = next)
	await wait_physics_frames(2)


func test_every_action_has_its_pad_binding() -> void:
	for action in PAD_BINDINGS:
		assert_eq(_bindings_of(action), PAD_BINDINGS[action], "pad bindings of %s" % action)


func test_the_move_actions_and_dash_use_a_half_way_dead_zone() -> void:
	for action in [&"move_left", &"move_right", &"move_up", &"move_down", &"dash"]:
		assert_eq(InputMap.action_get_deadzone(action), 0.5, "dead zone of %s" % action)


func test_pad_a_jumps() -> void:
	_pad_button(JOY_BUTTON_A, true)
	await wait_physics_frames(2)
	_pad_button(JOY_BUTTON_A, false)
	assert_lt(level.player.velocity.y, 0.0)


func test_pad_x_swings_the_katana() -> void:
	await _tap(JOY_BUTTON_X)
	assert_true(level.player.get_node("AttackPivot/SlashArc").visible)
	assert_eq(get_tree().get_nodes_in_group("shurikens").size(), 0)


func test_pad_y_throws_a_shuriken() -> void:
	await _tap(JOY_BUTTON_Y)
	assert_eq(get_tree().get_nodes_in_group("shurikens").size(), 1)


func test_rt_and_rb_each_dash() -> void:
	_pad_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await wait_physics_frames(2)
	assert_true(level.player.is_dashing(), "RT dashes")
	_pad_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await wait_physics_frames(60)
	assert_false(level.player.is_dashing(), "the dash has ended")
	_pad_button(JOY_BUTTON_RIGHT_SHOULDER, true)
	await wait_physics_frames(2)
	assert_true(level.player.is_dashing(), "RB dashes")
	_pad_button(JOY_BUTTON_RIGHT_SHOULDER, false)


func test_a_jittery_rt_pull_dashes_once() -> void:
	watch_signals(level.player)
	for value in [0.6, 0.8, 1.0, 0.9, 1.0]:
		_pad_axis(JOY_AXIS_TRIGGER_RIGHT, value)
		await wait_physics_frames(1)
	assert_signal_emit_count(level.player, "dashed", 1)


func test_a_half_tilted_stick_runs_at_full_speed() -> void:
	_pad_axis(JOY_AXIS_LEFT_X, 0.6)
	await wait_physics_frames(30)
	var stick_speed := level.player.velocity.x
	_pad_axis(JOY_AXIS_LEFT_X, 0.0)
	level.free()
	level = MainScene.instantiate()
	add_child_autofree(level)
	await wait_physics_frames(10)
	Input.action_press(&"move_right")
	await wait_physics_frames(30)
	var key_speed := level.player.velocity.x
	Input.action_release(&"move_right")
	assert_eq(stick_speed, key_speed)
	assert_eq(stick_speed, level.player.tuning.run_speed)


func test_stick_drift_does_not_walk() -> void:
	_pad_axis(JOY_AXIS_LEFT_X, 0.3)
	await wait_physics_frames(30)
	assert_eq(level.player.velocity.x, 0.0)


func test_stick_up_does_not_jump() -> void:
	_pad_axis(JOY_AXIS_LEFT_Y, -1.0)
	await wait_physics_frames(10)
	assert_true(level.player.is_on_floor())


func test_view_resets_the_level() -> void:
	level.restarted.connect(func(next: Level) -> void: fresh = next)
	await _tap(JOY_BUTTON_BACK)
	assert_not_null(fresh, "a fresh level replaces this one")


func test_start_opens_the_map() -> void:
	level.left_for_map.connect(func(next: ChapterMap) -> void: map = next)
	await _tap(JOY_BUTTON_START)
	assert_not_null(map)
	assert_eq(map.just_cleared, "")


func test_a_held_stick_steps_the_map_once() -> void:
	var chapter: Chapter = load(CHAPTER_PATH)
	for i in 3:
		Progress.mark_cleared(chapter.levels[i])
	await _open_map()
	await wait_seconds(0.1)
	var start := map.selected
	for value in [-0.6, -0.8, -1.0, -0.95, -1.0]:
		_pad_axis(JOY_AXIS_LEFT_X, value)
		await wait_physics_frames(1)
	assert_eq(map.selected, start - 1)
	_pad_axis(JOY_AXIS_LEFT_X, 0.0)
	await wait_physics_frames(2)
	_pad_axis(JOY_AXIS_LEFT_X, -1.0)
	await wait_physics_frames(2)
	assert_eq(map.selected, start - 2)


func test_a_direct_stick_flick_steps_both_ways() -> void:
	var chapter: Chapter = load(CHAPTER_PATH)
	for i in 3:
		Progress.mark_cleared(chapter.levels[i])
	await _open_map()
	await wait_seconds(0.1)
	var start := map.selected
	for value in [-1.0, 1.0, -1.0]:
		_pad_axis(JOY_AXIS_LEFT_X, value)
		await wait_physics_frames(2)
	assert_eq(map.selected, start - 1, "left, right, left ends one stop left of the start")


func _arrow_left(pressed: bool, echo: bool = false) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_LEFT
	event.physical_keycode = KEY_LEFT
	event.pressed = pressed
	event.echo = echo
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func test_a_held_key_steps_once_through_stick_noise_and_echoes() -> void:
	var chapter: Chapter = load(CHAPTER_PATH)
	for i in 3:
		Progress.mark_cleared(chapter.levels[i])
	await _open_map()
	await wait_seconds(0.1)
	var start := map.selected
	_arrow_left(true)
	await wait_physics_frames(1)
	_pad_axis(JOY_AXIS_LEFT_X, 0.0)
	await wait_physics_frames(1)
	_arrow_left(true, true)
	await wait_physics_frames(1)
	_arrow_left(false)
	assert_eq(map.selected, start - 1, "one step for the one key press")


func test_pad_a_starts_the_selected_level_on_the_map() -> void:
	level.free()  # the map never shares the tree with a running level
	await _open_map()
	await wait_seconds(0.1)
	await _tap(JOY_BUTTON_A)
	map = null
	assert_not_null(started)
