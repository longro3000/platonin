# ABOUTME: Test helper for e2e runs that play with real presses: send() parses an action event the way a device's press
# ABOUTME: or release arrives, and release() lets go of a list of actions (pit_escape.gd, super_guard_hook_loop.gd).
class_name RealInput
extends RefCounted


## Presses or releases action with a parsed input event, as a key or a pad button would.
static func send(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)


## Releases every action in actions.
static func release(actions: Array) -> void:
	for action: StringName in actions:
		send(action, false)
