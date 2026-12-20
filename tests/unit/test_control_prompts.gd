# ABOUTME: Unit tests for ControlPrompts' control names: the per-device name table, the every-key variants, and
# ABOUTME: filling {action} tokens in text templates.
extends GutTest

const KB := ControlPrompts.Device.KEYBOARD
const PAD := ControlPrompts.Device.PAD

## action: [keyboard, keyboard every key, pad, pad every key]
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


func test_names_follow_the_table() -> void:
	for action in NAMES:
		var row: Array = NAMES[action]
		assert_eq(ControlPrompts.name_of(action, KB), row[0], "%s keyboard" % action)
		assert_eq(ControlPrompts.name_of(action, KB, true), row[1], "%s keyboard every key" % action)
		assert_eq(ControlPrompts.name_of(action, PAD), row[2], "%s pad" % action)
		assert_eq(ControlPrompts.name_of(action, PAD, true), row[3], "%s pad every key" % action)


func test_fill_for_swaps_short_and_every_key_tokens() -> void:
	var template := "{dash} then {slash} on the ground"
	assert_eq(ControlPrompts.fill_for(template, KB), "Z then C on the ground")
	assert_eq(ControlPrompts.fill_for(template, PAD), "RT then X on the ground")
	assert_eq(ControlPrompts.fill_for("{dash+} dash", KB), "Z / L dash")


func test_fill_for_leaves_plain_text_alone() -> void:
	assert_eq(ControlPrompts.fill_for("no tokens here", PAD), "no tokens here")


func test_an_unknown_action_name_is_returned_as_is() -> void:
	assert_eq(ControlPrompts.name_of(&"fly", KB), "fly")


func test_fill_for_leaves_an_unknown_token_as_written() -> void:
	assert_eq(ControlPrompts.fill_for("{fly} now", PAD), "{fly} now")
	assert_eq(ControlPrompts.fill_for("{fly+}", PAD), "{fly+}")
