# ABOUTME: Integration tests for resetting the level with the R key or the HUD reset button.
# ABOUTME: A reset swaps in a fresh copy of the scene: player at spawn, full hearts, every enemy and dummy back.
extends GutTest

const MainScene := preload("res://scenes/main.tscn")

var level: Level
var fresh: Level


func before_each() -> void:
	fresh = null
	level = MainScene.instantiate()
	add_child_autofree(level)
	level.restarted.connect(func(next: Level) -> void: fresh = next)
	await wait_physics_frames(5)


func after_each() -> void:
	if is_instance_valid(fresh):
		fresh.free()


func _press_reset_key() -> void:
	var event := InputEventAction.new()
	event.action = &"reset"
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	event = InputEventAction.new()
	event.action = &"reset"
	event.pressed = false
	Input.parse_input_event(event)
	Input.flush_buffered_events()


## Leaves the level in a played state: hurt, moved, an enemy defeated, a dummy hit, goal reached.
func _mess_up_level() -> void:
	level.player.take_hit(2, 1.0)
	level.get_node("ArcherGroundB").take_hit(99, 1.0)
	level.get_node("DummySlashTarget").take_hit(1, 1.0)
	level.player.global_position = level.goal.global_position
	await wait_physics_frames(5)


func test_reset_key_is_bound_to_r() -> void:
	assert_true(InputMap.has_action(&"reset"))
	var keys := InputMap.action_get_events(&"reset").filter(func(e: InputEvent) -> bool: return e is InputEventKey).map(func(e: InputEvent) -> int: return e.physical_keycode)
	assert_has(keys, KEY_R)


func test_reset_key_swaps_in_a_fresh_level() -> void:
	_press_reset_key()
	await wait_physics_frames(2)
	assert_not_null(fresh, "restarted should hand over the fresh level")
	assert_ne(fresh, level)
	assert_eq(fresh.get_parent(), self)
	assert_false(is_instance_valid(level) and level.is_inside_tree(), "old level should leave the tree")


func test_fresh_level_is_back_to_its_starting_state() -> void:
	await _mess_up_level()
	level.restart()
	await wait_physics_frames(2)
	# A couple of frames of gravity have passed since the fresh level spawned the player.
	assert_almost_eq(fresh.player.global_position, fresh.spawn_point.global_position, Vector2(1, 8))
	assert_eq(fresh.player.health.hp, fresh.player.health.max_hp)
	assert_eq(fresh.health_bar.full_hearts(), fresh.player.health.max_hp)
	assert_false(fresh.is_complete)
	assert_false(fresh.complete_label.visible)
	assert_true(fresh.has_node("ArcherGroundB"), "defeated archer should be back")
	assert_eq(fresh.get_node("DummySlashTarget").hits_taken, 0)
	assert_eq(get_tree().get_nodes_in_group("enemies").size(), 2)


func test_reset_clears_flying_shurikens_and_effects() -> void:
	await _mess_up_level()
	level.restart()
	await wait_physics_frames(2)
	assert_eq(get_tree().get_nodes_in_group("shurikens").size(), 0)
	assert_eq(get_tree().get_nodes_in_group("damage_numbers").size(), 0)
	assert_eq(get_tree().get_nodes_in_group("hit_sparks").size(), 0)


func test_reset_button_restarts_the_level() -> void:
	var button: Button = level.get_node("HUD/ResetButton")
	assert_true(button.visible)
	button.pressed.emit()
	await wait_physics_frames(2)
	assert_not_null(fresh)


func test_reset_button_never_takes_keyboard_focus() -> void:
	# A focused button would be pressed by Space, which is also the jump key.
	var button: Button = level.get_node("HUD/ResetButton")
	assert_eq(button.focus_mode, Control.FOCUS_NONE)


func test_pressing_reset_twice_in_one_frame_swaps_once() -> void:
	level.restart()
	level.restart()
	await wait_physics_frames(2)
	var levels := get_children().filter(func(c: Node) -> bool: return c is Level)
	assert_eq(levels.size(), 1)


func test_fresh_level_is_playable() -> void:
	level.restart()
	await wait_physics_frames(2)
	var start_x := fresh.player.global_position.x
	var event := InputEventAction.new()
	event.action = &"move_right"
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await wait_physics_frames(20)
	event = InputEventAction.new()
	event.action = &"move_right"
	event.pressed = false
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	assert_gt(fresh.player.global_position.x, start_x + 20.0)
