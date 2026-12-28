# ABOUTME: Integration tests for the slot screen: three slot lines with their progress, a cursor that starts on the last slot
# ABOUTME: played, picking used and empty slots, and the 2 second hold that deletes a slot (and the ways it is cancelled).
extends GutTest

const TitleScene := preload("res://scenes/title.tscn")
const SLOTS_ROOT := "user://test_title_slots/"
const CHAPTER_ONE := "res://resources/chapter_1.tres"
const CHAPTER_FOUR_FIRST := "res://scenes/levels/level_4_1.tscn"

var title: TitleScreen
var campaign: Campaign
var started: ChapterMap


func before_each() -> void:
	_wipe_root()
	Progress.slots = SaveSlots.new(SLOTS_ROOT)
	campaign = load("res://resources/campaign.tres")
	title = null
	started = null


func after_each() -> void:
	RealInput.release([&"move_up", &"move_down", &"reset", &"jump", &"ui_accept"])
	Input.flush_buffered_events()
	if is_instance_valid(started):
		started.free()
	Progress.use_file("user://test_progress.cfg", true)
	Progress.slots = SaveSlots.new(SaveSlots.SCRIPT_RUN_ROOT)
	_wipe_root()


func _wipe_root() -> void:
	var dir := DirAccess.open(SLOTS_ROOT)
	if dir == null:
		return
	for file in dir.get_files():
		dir.remove(file)


## Gives a slot some progress by clearing the first levels of chapter 1 in it.
func _fill_slot(slot: int, cleared: int) -> void:
	Progress.use_slot(slot)
	var chapter: Chapter = load(CHAPTER_ONE)
	for i in cleared:
		Progress.mark_cleared(chapter.levels[i])


func _open(grace: float = 0.0) -> void:
	title = TitleScene.instantiate()
	title.input_grace = grace
	add_child_autofree(title)
	title.set_process(false)
	title.slot_started.connect(func(map: ChapterMap) -> void: started = map)
	await wait_physics_frames(2)


func _press(action: StringName) -> void:
	RealInput.send(action, true)
	Input.flush_buffered_events()
	await wait_physics_frames(1)
	RealInput.send(action, false)
	Input.flush_buffered_events()
	await wait_physics_frames(1)


func _hold(action: StringName) -> void:
	RealInput.send(action, true)
	Input.flush_buffered_events()
	await wait_physics_frames(1)


func _let_go(action: StringName) -> void:
	RealInput.send(action, false)
	Input.flush_buffered_events()
	await wait_physics_frames(1)


func test_lists_three_slots_with_their_progress() -> void:
	_fill_slot(2, 2)
	Progress.slots.set_last_played(1)
	await _open()
	var lines := title.slot_lines()
	assert_eq(lines.size(), 3)
	assert_eq(lines[0], "> Slot 1   Empty - New Game")
	assert_eq(lines[1], "  Slot 2   " + Progress.slots.summary(2, campaign))
	assert_true(lines[1].contains("2/"), "slot 2 shows its two cleared levels")
	assert_eq(lines[2], "  Slot 3   Empty - New Game")


func test_cursor_starts_on_the_last_slot_played() -> void:
	Progress.slots.set_last_played(3)
	await _open()
	assert_eq(title.selected, 3)
	assert_true(title.slot_lines()[2].begins_with("> Slot 3"))


func test_up_and_down_move_one_slot_per_push() -> void:
	Progress.slots.set_last_played(2)
	await _open()
	await _press(&"move_down")
	assert_eq(title.selected, 3)
	await _press(&"move_down")
	assert_eq(title.selected, 3, "the cursor stops at the last slot")
	await _press(&"move_up")
	await _press(&"move_up")
	assert_eq(title.selected, 1)
	await _press(&"move_up")
	assert_eq(title.selected, 1, "the cursor stops at the first slot")


func test_a_held_direction_steps_only_once() -> void:
	Progress.slots.set_last_played(1)
	await _open()
	await _hold(&"move_down")
	await _hold(&"move_down")
	assert_eq(title.selected, 2)


func test_input_is_ignored_during_the_grace() -> void:
	Progress.slots.set_last_played(1)
	await _open(5.0)
	await _press(&"move_down")
	await _press(&"jump")
	assert_eq(title.selected, 1)
	assert_null(started)


func test_picking_a_used_slot_opens_its_chapter_on_the_map() -> void:
	_fill_slot(2, 2)
	Progress.slots.set_last_played(2)
	var expected: Chapter = Progress.slots.load_slot(2).current_chapter(campaign)
	await _open()
	await _press(&"jump")
	await wait_physics_frames(2)
	assert_not_null(started, "slot_started was emitted with the map")
	assert_eq(started.chapter, expected)
	assert_eq(Progress.active_slot(), 2)
	assert_true(Progress.progress.is_cleared(load(CHAPTER_ONE).levels[0]), "the slot's progress is loaded")


func test_picking_an_empty_slot_starts_a_new_game_on_chapter_1() -> void:
	_fill_slot(1, 2)
	Progress.slots.set_last_played(3)
	await _open()
	await _press(&"ui_accept")
	await wait_physics_frames(2)
	assert_not_null(started)
	assert_eq(started.chapter, campaign.chapters[0])
	assert_eq(Progress.active_slot(), 3)
	assert_eq(Progress.progress.cleared_count(campaign.chapters[0]), 0, "an empty slot starts with nothing cleared")


func test_clicking_a_slot_line_plays_it() -> void:
	_fill_slot(2, 1)
	Progress.slots.set_last_played(1)
	await _open()
	var line: Label = title.get_node("UI/Slot2")
	var at := line.get_global_rect().get_center()
	var window_point := get_tree().root.get_final_transform() * at
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = window_point
		event.global_position = window_point
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	await wait_physics_frames(3)
	assert_not_null(started)
	assert_eq(Progress.active_slot(), 2)


func test_short_hold_does_not_delete() -> void:
	_fill_slot(2, 2)
	Progress.slots.set_last_played(2)
	await _open()
	await _hold(&"reset")
	title._process(1.9)
	assert_gt(title.delete_progress(), 0.9)
	assert_lt(title.delete_progress(), 1.0)
	await _let_go(&"reset")
	assert_true(Progress.slots.is_used(2), "a 1.9 second hold keeps the slot")
	assert_eq(title.delete_progress(), 0.0)


func test_full_hold_deletes_the_slot() -> void:
	_fill_slot(2, 2)
	Progress.slots.set_last_played(2)
	await _open()
	await _hold(&"reset")
	title._process(TitleScreen.DELETE_HOLD)
	assert_false(Progress.slots.is_used(2))
	assert_true(FileAccess.file_exists(SLOTS_ROOT + "slot_2.deleted.cfg"), "a recoverable copy is kept")
	assert_eq(title.slot_lines()[1], "> Slot 2   Empty - New Game")
	assert_eq(title.delete_progress(), 0.0)
	await _let_go(&"reset")


func test_a_held_reset_deletes_only_once() -> void:
	_fill_slot(2, 2)
	Progress.slots.set_last_played(2)
	await _open()
	await _hold(&"reset")
	title._process(TitleScreen.DELETE_HOLD)
	_fill_slot(2, 1)
	title._process(TitleScreen.DELETE_HOLD)
	assert_true(Progress.slots.is_used(2), "the same press does not delete the next save made in the slot")
	await _let_go(&"reset")


func test_moving_the_cursor_cancels_the_hold() -> void:
	_fill_slot(1, 2)
	_fill_slot(2, 2)
	Progress.slots.set_last_played(1)
	await _open()
	await _hold(&"reset")
	title._process(1.5)
	await _press(&"move_down")
	assert_eq(title.delete_progress(), 0.0)
	title._process(1.0)
	assert_true(Progress.slots.is_used(1))
	assert_true(Progress.slots.is_used(2), "the slot moved onto is not deleted by the old hold")
	await _let_go(&"reset")


func test_reset_on_an_empty_slot_does_nothing() -> void:
	Progress.slots.set_last_played(1)
	await _open()
	await _hold(&"reset")
	title._process(1.0)
	assert_eq(title.delete_progress(), 0.0)
	assert_eq(title.slot_lines()[0], "> Slot 1   Empty - New Game")
	await _let_go(&"reset")


func test_hold_shows_the_warning_line() -> void:
	_fill_slot(2, 2)
	Progress.slots.set_last_played(2)
	await _open()
	await _hold(&"reset")
	title._process(0.5)
	assert_eq(title.slot_lines()[1], "Hold %s to delete Slot 2" % Controls.fill("{reset}"))
	assert_eq(Controls.fill("{reset}"), "R", "on the keyboard the key is R")
	await _let_go(&"reset")
	assert_true(title.slot_lines()[1].begins_with("> Slot 2"))


func test_the_controls_hint_names_the_keys() -> void:
	await _open()
	var hint: Label = title.get_node("UI/HintLabel")
	assert_eq(hint.text, Controls.fill("{move_up}/{move_down} choose   {jump} play   Hold {reset} to delete"))
