# ABOUTME: Integration tests for the attack key bindings: X (or K) throws a shuriken, C (or J) swings the katana,
# ABOUTME: checked in the input map, through real key presses in the level, and in the HUD controls hint.
extends GutTest

const MainScene := preload("res://scenes/main.tscn")

var level: Level


func before_each() -> void:
	level = MainScene.instantiate()
	add_child_autofree(level)
	await wait_physics_frames(10)


func after_each() -> void:
	for node in get_tree().get_nodes_in_group("shurikens"):
		node.free()


func _keys(action: StringName) -> Array:
	return InputMap.action_get_events(action).filter(func(e: InputEvent) -> bool: return e is InputEventKey).map(func(e: InputEvent) -> int: return e.physical_keycode)


func _press_key(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await wait_physics_frames(2)


func test_x_and_k_throw_a_shuriken() -> void:
	assert_eq(_keys(&"throw"), [KEY_K, KEY_X])


func test_c_and_j_swing_the_katana() -> void:
	assert_eq(_keys(&"slash"), [KEY_J, KEY_C])


func test_pressing_x_throws_a_shuriken() -> void:
	await _press_key(KEY_X)
	assert_eq(get_tree().get_nodes_in_group("shurikens").size(), 1)
	assert_ne(level.player.get_node("Sprite").animation, &"slash")


func test_pressing_c_swings_the_katana() -> void:
	await _press_key(KEY_C)
	assert_true(level.player.get_node("AttackPivot/SlashArc").visible)
	assert_eq(get_tree().get_nodes_in_group("shurikens").size(), 0)


func test_hud_hint_shows_the_new_keys() -> void:
	var hint: String = level.get_node("HUD/ControlsLabel").text
	assert_string_contains(hint, "C / J katana")
	assert_string_contains(hint, "X / K shuriken")
	assert_string_contains(hint, "Z / L dash")


func test_pressing_z_dashes() -> void:
	await _press_key(KEY_Z)
	assert_true(level.player.is_dashing())
