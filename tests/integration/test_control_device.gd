# ABOUTME: Integration tests for the Controls autoload: which input device was used last, the device_changed signal,
# ABOUTME: and ControlText labels that rewrite themselves as the device changes.
extends GutTest

const KB := ControlPrompts.Device.KEYBOARD
const PAD := ControlPrompts.Device.PAD


func before_each() -> void:
	Controls.device = KB


func after_each() -> void:
	_pad_axis(JOY_AXIS_LEFT_X, 0.0)
	_pad_axis(JOY_AXIS_LEFT_Y, 0.0)
	Controls.device = KB


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _pad_button(index: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = pressed
	_send(event)


func _pad_axis(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	_send(event)


func _key(keycode: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = pressed
	_send(event)


func test_the_device_starts_as_keyboard() -> void:
	var fresh := ControlPrompts.new()
	assert_eq(fresh.device, KB)
	fresh.free()


func test_a_pad_button_switches_to_pad_and_a_key_switches_back() -> void:
	watch_signals(Controls)
	_pad_button(JOY_BUTTON_A, true)
	_pad_button(JOY_BUTTON_A, false)
	assert_eq(Controls.device, PAD)
	_key(KEY_Q, true)
	_key(KEY_Q, false)
	assert_eq(Controls.device, KB)
	assert_signal_emit_count(Controls, "device_changed", 2)
	assert_signal_emitted_with_parameters(Controls, "device_changed", [PAD], 0)
	assert_signal_emitted_with_parameters(Controls, "device_changed", [KB], 1)


func test_a_repeated_pad_press_does_not_signal_again() -> void:
	watch_signals(Controls)
	_pad_button(JOY_BUTTON_A, true)
	_pad_button(JOY_BUTTON_A, false)
	_pad_button(JOY_BUTTON_X, true)
	_pad_button(JOY_BUTTON_X, false)
	assert_signal_emit_count(Controls, "device_changed", 1)


func test_stick_drift_below_the_dead_zone_keeps_the_keyboard() -> void:
	_pad_axis(JOY_AXIS_LEFT_X, 0.3)
	_pad_axis(JOY_AXIS_LEFT_Y, -0.2)
	assert_eq(Controls.device, KB)
	_pad_axis(JOY_AXIS_LEFT_X, 0.6)
	assert_eq(Controls.device, PAD)


func test_a_mouse_click_switches_to_keyboard() -> void:
	_pad_button(JOY_BUTTON_A, true)
	_pad_button(JOY_BUTTON_A, false)
	assert_eq(Controls.device, PAD)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	_send(click)
	assert_eq(Controls.device, KB)


func test_control_text_fills_its_label_and_follows_the_device() -> void:
	var label := Label.new()
	var text := ControlText.new()
	text.template = "Reset ({reset})"
	label.add_child(text)
	add_child_autofree(label)
	assert_eq(label.text, "Reset (R)")
	_pad_button(JOY_BUTTON_A, true)
	_pad_button(JOY_BUTTON_A, false)
	assert_eq(label.text, "Reset (View)")

	var button := Button.new()
	var button_text := ControlText.new()
	button_text.template = "Reset ({reset})"
	button.add_child(button_text)
	add_child_autofree(button)
	assert_eq(button.text, "Reset (View)")
	_key(KEY_Q, true)
	_key(KEY_Q, false)
	assert_eq(button.text, "Reset (R)")


func test_setting_the_template_refreshes_the_text() -> void:
	var label := Label.new()
	var text := ControlText.new()
	label.add_child(text)
	add_child_autofree(label)
	text.template = "Throw ({throw})"
	assert_eq(label.text, "Throw (X)")
