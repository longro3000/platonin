# ABOUTME: Tracks which input device the player used last (keyboard or pad) and names each action's control for that
# ABOUTME: device, so on-screen text can show the right keys. Registered as the Controls autoload.
class_name ControlPrompts
extends Node

enum Device { KEYBOARD, PAD }

signal device_changed(device: int)

## Pad stick deflection that counts as the player using the pad; matches the move actions' dead zone.
const STICK_DEAD_ZONE := 0.5

## action: [keyboard, keyboard every key, pad, pad every key]. `move` is a pseudo-action for hint lines.
const NAMES := {
	&"move": ["Arrows", "Arrows / A D", "Stick", "Stick / D-pad"],
	&"move_left": ["Left", "Left / A", "Left", "Left"],
	&"move_right": ["Right", "Right / D", "Right", "Right"],
	&"move_up": ["Up", "Up / W", "Up", "Up"],
	&"move_down": ["Down", "Down / S", "Down", "Down"],
	&"jump": ["Space", "Space / W", "A", "A"],
	&"dash": ["Z", "Z / L", "RT", "RT / RB"],
	&"slash": ["C", "C / J", "X", "X"],
	&"throw": ["X", "X / K", "Y", "Y"],
	&"hook": ["I", "I", "B", "B"],
	&"reset": ["R", "R", "View", "View"],
	&"map": ["M", "M", "Start", "Start"],
	&"ui_accept": ["Space / Enter or click", "Space / Enter or click", "A", "A"],
}

static var _token := RegEx.create_from_string("\\{([a-z_]+)(\\+?)\\}")

var device: Device = Device.KEYBOARD


static func name_of(action: StringName, for_device: Device, every_key: bool = false) -> String:
	if not NAMES.has(action):
		return String(action)
	var column := (2 if for_device == Device.PAD else 0) + (1 if every_key else 0)
	return NAMES[action][column]


## Replaces each {action} with its short name and each {action+} with every key. Other text, and tokens naming an
## unknown action, stay as written.
static func fill_for(template: String, for_device: Device) -> String:
	var result := template
	# Replace from the end so earlier match offsets stay valid.
	var matches := _token.search_all(template)
	matches.reverse()
	for found in matches:
		var action := StringName(found.get_string(1))
		if not NAMES.has(action):
			continue
		var label := name_of(action, for_device, found.get_string(2) == "+")
		result = result.substr(0, found.get_start()) + label + result.substr(found.get_end())
	return result


func fill(template: String) -> String:
	return fill_for(template, device)


func _input(event: InputEvent) -> void:
	observe(event)


func observe(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		_use(Device.KEYBOARD)
	elif event is InputEventMouseButton and event.pressed:
		_use(Device.KEYBOARD)
	elif event is InputEventJoypadButton and event.pressed:
		_use(Device.PAD)
	elif event is InputEventJoypadMotion and absf(event.axis_value) >= STICK_DEAD_ZONE:
		_use(Device.PAD)


func _use(used: Device) -> void:
	if used == device:
		return
	device = used
	device_changed.emit(device)
