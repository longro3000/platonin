# ABOUTME: Integration tests for on-screen control text: the HUD line and buttons, the chapter map hint and the boss
# ABOUTME: skill card name the keys or the pad's buttons, whichever device the player used last.
extends GutTest

const MainScene := preload("res://scenes/main.tscn")
const MapScene := preload("res://scenes/chapter_map.tscn")
const BOSS_LEVEL := "res://scenes/levels/level_1_6.tscn"
const TUNINGS := [
	"res://resources/gate_warden_tuning.tres",
	"res://resources/roof_stalker_tuning.tres",
	"res://resources/kagari_tuning.tres",
]

var level: Level


func before_each() -> void:
	Controls.device = ControlPrompts.Device.KEYBOARD
	Progress.clear()
	Engine.time_scale = 1.0


func after_each() -> void:
	if is_instance_valid(level):
		level.free()
	for group in ["damage_numbers", "hit_sparks", "shockwaves"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()
	Controls.device = ControlPrompts.Device.KEYBOARD
	Progress.clear()
	Engine.time_scale = 1.0


func _press_pad_button() -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = JOY_BUTTON_A
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _press_key() -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_SPACE
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _open_main() -> void:
	level = MainScene.instantiate()
	add_child(level)
	await wait_physics_frames(3)


func test_the_hud_line_reads_as_today_on_the_keyboard() -> void:
	await _open_main()
	assert_eq(
		level.get_node("HUD/ControlsLabel").text,
		"Arrows / A D move  -  Space / W jump  -  Z / L dash  -  C / J katana  -  X / K shuriken  -  R reset  -  M map"
	)


func test_the_hud_line_names_pad_buttons_after_a_pad_press() -> void:
	await _open_main()
	_press_pad_button()
	assert_eq(
		level.get_node("HUD/ControlsLabel").text,
		"Stick / D-pad move  -  A jump  -  LT / LB dash  -  X katana  -  Y shuriken  -  View reset  -  Start map"
	)
	_press_key()
	assert_string_contains(level.get_node("HUD/ControlsLabel").text, "Arrows / A D move")


func test_the_reset_and_map_buttons_name_the_device() -> void:
	await _open_main()
	assert_eq(level.get_node("HUD/ResetButton").text, "Reset (R)")
	assert_eq(level.get_node("HUD/MapButton").text, "Map (M)")
	_press_pad_button()
	assert_eq(level.get_node("HUD/ResetButton").text, "Reset (View)")
	assert_eq(level.get_node("HUD/MapButton").text, "Map (Start)")


func test_the_chapter_map_hint_names_the_device() -> void:
	var map: ChapterMap = MapScene.instantiate()
	add_child_autofree(map)
	await wait_physics_frames(2)
	var hint: Label = map.get_node("UI/HintLabel")
	assert_eq(hint.text, "Left / Right choose a level  -  Space / Enter or click to play  -  M Slots")
	_press_pad_button()
	assert_eq(hint.text, "Left / Right choose a level  -  A to play  -  Start Slots")


func test_the_skill_card_follows_a_device_change_while_shown() -> void:
	level = load(BOSS_LEVEL).instantiate()
	add_child(level)
	await wait_physics_frames(3)
	var arena: BossArena = level.get_node("BossArena")
	level.player.respawn_at(Vector2(arena.trigger_x + 40.0, level.spawn_point.global_position.y))
	await wait_physics_frames(3)
	await wait_seconds(arena.intro_time + 0.2)
	arena.boss().take_hit(999, arena.boss().facing())
	await wait_seconds(arena.slow_motion_time * arena.slow_motion_scale + 0.1)
	var card: Control = level.get_node("HUD/SkillCard")
	assert_true(card.visible)
	assert_string_contains(card.get_node("HowTo").text, "Z then C")
	_press_pad_button()
	assert_string_contains(card.get_node("HowTo").text, "LT then X")


func test_every_boss_how_to_fills_without_braces_left() -> void:
	for path in TUNINGS:
		var tuning: BossTuning = load(path)
		for device in [ControlPrompts.Device.KEYBOARD, ControlPrompts.Device.PAD]:
			var text := ControlPrompts.fill_for(tuning.skill_how_to, device)
			assert_false(text.contains("{") or text.contains("}"), "%s on device %d: %s" % [path, device, text])
