# ABOUTME: Integration tests for the chapter map: stops locked/open/cleared from saved progress, a cursor that only visits
# ABOUTME: open stops, starting levels by key or click, the walk after a clear, the next chapter, and resetting a chapter.
extends GutTest

const MapScene := preload("res://scenes/chapter_map.tscn")
const CHAPTER_PATH := "res://resources/chapter_1.tres"
const CHAPTER_TWO_PATH := "res://resources/chapter_2.tres"
const CHAPTER_FOUR_PATH := "res://resources/chapter_4.tres"
## 4-8, the Super Guard's semi-boss arena: its stop stands on from 4-7 along the descent, clear of the next-chapter label.
const SUPER_GUARD_LEVEL := "res://scenes/levels/level_4_8.tscn"
const SUPER_GUARD_STOP := Vector2(1160, 574)

var chapter: Chapter
var chapter_two: Chapter
var map: ChapterMap
var started: Level


func before_each() -> void:
	chapter = load(CHAPTER_PATH)
	chapter_two = load(CHAPTER_TWO_PATH)
	started = null
	Progress.clear()


func after_each() -> void:
	if is_instance_valid(started):
		started.free()
	Progress.clear()


func _clear_levels(count: int) -> void:
	for i in count:
		Progress.mark_cleared(chapter.levels[i])


func _clear_chapter_one() -> void:
	_clear_levels(chapter.levels.size())


func _open_map(just_cleared: String = "", came_from: String = "") -> void:
	map = MapScene.instantiate()
	map.just_cleared = just_cleared
	map.came_from = came_from
	map.reveal_delay = 0.1
	map.input_grace = 0.0
	add_child_autofree(map)
	map.level_started.connect(func(level: Level) -> void: started = level)
	await wait_physics_frames(2)


func _press(action: StringName) -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	await wait_physics_frames(2)


## Clicks at a point in game (viewport) coordinates. Mouse events arrive in window coordinates, and the headless
## window is far smaller than the 1280x720 game, so the point is mapped through the stretch.
func _click(at: Vector2) -> void:
	var window_point := get_tree().root.get_final_transform() * at
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = window_point
		event.global_position = window_point
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	await wait_physics_frames(2)


func _states() -> Array:
	return map.stops().map(func(stop: MapStop) -> MapStop.State: return stop.state)


## Index of chapter 1's last level, its boss level.
func _last() -> int:
	return chapter.levels.size() - 1


## Stop states for chapter 1 with the first `cleared` levels cleared: those, then one open stop, the rest locked.
func _expected_states(cleared: int) -> Array:
	var states := []
	for i in chapter.levels.size():
		if i < cleared:
			states.append(MapStop.State.CLEARED)
		elif i == cleared:
			states.append(MapStop.State.OPEN)
		else:
			states.append(MapStop.State.LOCKED)
	return states


## Lit road segments (one between each pair of stops) with the first `lit` of them lit.
func _expected_road(lit: int) -> Array:
	var segments := []
	for i in chapter.levels.size() - 1:
		segments.append(i < lit)
	return segments


func test_the_game_opens_on_the_slot_screen() -> void:
	assert_eq(ProjectSettings.get_setting("application/run/main_scene"), "res://scenes/title.tscn")


func test_one_stop_per_level_labelled_with_its_code_and_title() -> void:
	await _open_map()
	var stops := map.stops()
	assert_eq(stops.size(), chapter.levels.size())
	for i in stops.size():
		var level: Level = load(chapter.levels[i]).instantiate()
		assert_string_contains(stops[i].label_text(), "1-%d" % (i + 1))
		assert_string_contains(stops[i].label_text(), level.level_title)
		level.free()


func test_stops_run_left_to_right_along_the_road() -> void:
	await _open_map()
	var stops := map.stops()
	for i in range(1, stops.size()):
		assert_gt(stops[i].position.x, stops[i - 1].position.x)


func test_new_game_opens_only_the_first_level() -> void:
	await _open_map()
	assert_eq(_states(), _expected_states(0))
	assert_eq(map.selected, 0)
	assert_eq(map.road().lit_segments(), _expected_road(0))


func test_cleared_levels_light_the_road_to_the_next_open_stop() -> void:
	_clear_levels(2)
	await _open_map()
	assert_eq(_states(), _expected_states(2))
	assert_eq(map.road().lit_segments(), _expected_road(2))
	assert_eq(map.selected, 2, "the cursor starts at the next level to play")


func test_cursor_never_moves_onto_a_locked_stop() -> void:
	_clear_levels(1)
	await _open_map()
	assert_eq(map.selected, 1)
	await _press(&"move_right")
	assert_eq(map.selected, 1)
	await _press(&"move_left")
	assert_eq(map.selected, 0)
	await _press(&"move_left")
	assert_eq(map.selected, 0, "stops at the first level")


func test_cursor_sits_on_the_selected_stop() -> void:
	_clear_levels(1)
	await _open_map()
	await _press(&"move_left")
	await wait_seconds(map.WALK_TIME + 0.1)
	var cursor: Node2D = map.get_node("Cursor")
	assert_almost_eq(cursor.position.x, map.stops()[0].position.x, 1.0)


func test_info_shows_the_selected_level_and_progress() -> void:
	_clear_levels(2)
	await _open_map()
	assert_string_contains(map.get_node("UI/ProgressLabel").text, "2 / %d" % chapter.levels.size())
	var info: String = map.get_node("UI/InfoLabel").text
	assert_string_contains(info, "1-3")
	await _press(&"move_left")
	assert_string_contains(map.get_node("UI/InfoLabel").text, "Cleared")


func test_accept_starts_the_selected_level_in_place_of_the_map() -> void:
	_clear_levels(1)
	await _open_map()
	await _press(&"ui_accept")
	assert_not_null(started)
	assert_eq(started.scene_file_path, chapter.levels[1])
	assert_eq(started.get_parent(), self)
	assert_false(is_instance_valid(map) and map.is_inside_tree(), "the map leaves the tree")


func test_jump_also_starts_the_selected_level() -> void:
	await _open_map()
	await _press(&"jump")
	assert_not_null(started)
	assert_eq(started.scene_file_path, chapter.levels[0])


func test_clicking_an_open_stop_starts_it() -> void:
	_clear_levels(2)
	await _open_map()
	await _click(map.stops()[1].global_position)
	assert_not_null(started)
	assert_eq(started.scene_file_path, chapter.levels[1])


func test_clicking_a_locked_stop_does_nothing() -> void:
	await _open_map()
	await _click(map.stops()[3].global_position)
	assert_null(started)
	assert_eq(map.selected, 0)


func test_after_a_clear_the_cursor_walks_on_to_the_next_level() -> void:
	_clear_levels(1)
	await _open_map(chapter.levels[0])
	assert_eq(map.selected, 0, "starts on the level just cleared")
	await wait_seconds(map.reveal_delay + map.WALK_TIME + 0.2)
	assert_eq(map.selected, 1)
	assert_almost_eq(map.get_node("Cursor").position.x, map.stops()[1].position.x, 1.0)


func test_chapter_complete_banner_only_once_every_level_is_cleared() -> void:
	_clear_levels(_last())
	await _open_map()
	assert_false(map.get_node("UI/ChapterCompleteLabel").visible)
	map.free()
	_clear_chapter_one()
	await _open_map(chapter.levels[_last()])
	assert_true(map.get_node("UI/ChapterCompleteLabel").visible)


func test_presses_right_as_the_map_opens_are_ignored() -> void:
	map = MapScene.instantiate()
	add_child_autofree(map)
	map.level_started.connect(func(level: Level) -> void: started = level)
	await _press(&"jump")
	assert_null(started, "a jump still held from the level does not start one")
	assert_false(map.is_listening())
	await wait_seconds(map.input_grace)
	assert_true(map.is_listening())
	await _press(&"jump")
	assert_not_null(started)


func test_presses_are_ignored_while_hopmaru_walks_on_after_a_clear() -> void:
	_clear_levels(1)
	await _open_map(chapter.levels[0])
	await _press(&"jump")
	assert_null(started, "does not replay the level just cleared")
	await wait_seconds(map.reveal_delay + map.WALK_TIME + 0.1)
	await _press(&"jump")
	assert_not_null(started)
	assert_eq(started.scene_file_path, chapter.levels[1])


# --- chapters ---

func test_stops_are_laid_out_from_the_chapter() -> void:
	await _open_map()
	assert_eq(map.stops().size(), chapter.map_stops.size())
	for i in map.stops().size():
		assert_eq(map.stops()[i].position, chapter.map_stops[i])


func test_every_chapter_s_stops_and_names_fit_on_screen_centred_under_their_stops() -> void:
	var campaign: Campaign = load("res://resources/campaign.tres")
	var screen := Rect2(Vector2.ZERO, Vector2(
		ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height")))
	for shown: Chapter in campaign.chapters:
		await _open_map("", shown.levels[0])
		assert_eq(map.chapter, shown)
		var stops: Array = map.stops()
		# The chapter labels in the corners: the previous one shows from chapter 2 on, the next one on every chapter
		# that leads on (each one will).
		var corners: Array[Label] = [map.get_node("UI/NextChapterLabel")]
		if shown.number > 1:
			corners.append(map.get_node("UI/PrevChapterLabel"))
		for stop: Node2D in stops:
			var name_box := (stop.get_node("Name") as Label).get_global_rect()
			var marker := stop.get_node("Marker") as Sprite2D
			var marker_box := marker.get_global_transform() * marker.get_rect()
			var where := "%s on chapter %d's map" % [stop.label_text().replace("\n", " "), shown.number]
			assert_true(screen.encloses(name_box), "%s fits on screen (%s)" % [where, name_box])
			assert_almost_eq(name_box.get_center().x, stop.global_position.x, 1.0, where + " is centred under its stop")
			for corner in corners:
				var corner_box := corner.get_global_rect()
				assert_false(name_box.intersects(corner_box), "%s's name stays clear of %s (%s, %s)" % [where, corner.name,
					name_box, corner_box])
				assert_false(marker_box.intersects(corner_box), "%s's marker stays clear of %s" % [where, corner.name])
		map.free()


func test_each_chapter_shows_its_own_backdrop() -> void:
	_clear_chapter_one()
	var two: Chapter = load(CHAPTER_TWO_PATH)
	for path in two.levels:
		Progress.mark_cleared(path)
	await _open_map(two.levels[-1])
	assert_eq(map.get_node("Backdrop").scene_file_path, "res://scenes/backdrop.tscn", "the village for chapter 2")
	await _press(&"move_right")
	assert_eq(map.chapter.number, 3)
	await wait_physics_frames(1)
	assert_eq(map.get_node("Backdrop").scene_file_path, "res://scenes/bamboo_backdrop.tscn", "the bamboo grove")
	assert_eq(map.get_children().filter(func(child: Node) -> bool: return child is Backdrop).size(), 1, "only one")
	await _press(&"move_left")
	await wait_physics_frames(1)
	assert_eq(map.get_node("Backdrop").scene_file_path, "res://scenes/backdrop.tscn", "back to the village")


func test_a_fresh_game_opens_on_chapter_one() -> void:
	await _open_map()
	assert_eq(map.chapter, chapter)
	assert_string_contains(map.get_node("UI/TitleLabel").text, "Chapter 1")


func test_chapter_two_stays_shut_until_chapter_one_is_cleared() -> void:
	_clear_levels(_last())
	await _open_map()
	assert_eq(map.selected, _last(), "on the boss level, the one left to beat")
	await _press(&"move_right")
	assert_eq(map.chapter, chapter, "still chapter 1")
	assert_false(map.get_node("UI/NextChapterLabel").visible)


func test_right_from_the_last_stop_walks_on_into_chapter_two() -> void:
	_clear_chapter_one()
	await _open_map(chapter.levels[_last()])
	assert_true(map.get_node("UI/NextChapterLabel").visible, "the way on is shown")
	await _press(&"move_right")
	assert_eq(map.chapter, chapter_two)
	assert_eq(map.selected, 0)
	assert_eq(map.stops().size(), chapter_two.levels.size())
	var states := _states()
	assert_eq(states[0], MapStop.State.OPEN)
	assert_true(states.slice(1).all(func(state: MapStop.State) -> bool: return state == MapStop.State.LOCKED),
		"the rest locked: %s" % [states])
	assert_string_contains(map.get_node("UI/TitleLabel").text, "Chapter 2")
	assert_string_contains(map.get_node("UI/InfoLabel").text, "2-1")
	assert_false(map.get_node("UI/ChapterCompleteLabel").visible)


func test_left_from_the_first_stop_walks_back_to_chapter_one() -> void:
	_clear_chapter_one()
	await _open_map()
	assert_eq(map.chapter, chapter_two)
	assert_true(map.get_node("UI/PrevChapterLabel").visible)
	await _press(&"move_left")
	assert_eq(map.chapter, chapter)
	assert_eq(map.selected, _last(), "on chapter 1's last stop")
	assert_false(map.get_node("UI/PrevChapterLabel").visible, "nothing before chapter 1")


func test_the_map_opens_on_the_chapter_in_play() -> void:
	_clear_chapter_one()
	await _open_map()
	assert_eq(map.chapter, chapter_two)
	assert_eq(map.selected, 0)


func test_leaving_a_level_for_the_map_shows_that_level() -> void:
	_clear_chapter_one()
	Progress.mark_cleared(chapter_two.levels[0])
	await _open_map("", chapter.levels[2])
	assert_eq(map.chapter, chapter, "the chapter of the level just left")
	assert_eq(map.selected, 2, "on the level just left")


func test_chapter_two_levels_start_from_its_map() -> void:
	_clear_chapter_one()
	await _open_map()
	await _press(&"ui_accept")
	assert_not_null(started)
	assert_eq(started.scene_file_path, chapter_two.levels[0])


func test_after_clearing_chapter_two_s_first_level_hopmaru_walks_on_within_it() -> void:
	_clear_chapter_one()
	Progress.mark_cleared(chapter_two.levels[0])
	await _open_map(chapter_two.levels[0])
	assert_eq(map.chapter, chapter_two)
	await wait_seconds(map.reveal_delay + map.WALK_TIME + 0.2)
	assert_eq(map.selected, 1)


# --- secret hearts and rerun difficulty ---

func test_the_chapter_says_whether_its_secret_heart_is_found() -> void:
	await _open_map()
	assert_string_contains(map.get_node("UI/ProgressLabel").text, "Secret heart: hidden")
	map.free()
	Progress.mark_secret_found(chapter.levels[3])
	await _open_map()
	assert_string_contains(map.get_node("UI/ProgressLabel").text, "Secret heart: found")


func test_opening_the_map_sends_every_level_s_extra_foes_away() -> void:
	_clear_levels(2)
	Progress.add_extra_foe(chapter.levels[0], 5)
	Progress.add_extra_foe(chapter.levels[_last()], 10)
	Progress.add_extra_foe(chapter_two.levels[0], 5)
	await _open_map()
	assert_eq(Progress.progress.extra_foes(chapter.levels[0]), 0)
	assert_eq(Progress.progress.extra_foes(chapter.levels[_last()]), 0, "the boss calms down too")
	assert_eq(Progress.progress.extra_foes(chapter_two.levels[0]), 0)
	assert_eq(Progress.progress.cleared_count(chapter), 2, "cleared levels stay cleared")
	assert_false(map.get_node("UI/InfoLabel").text.contains("extra foe"))


func test_the_map_has_no_reset_chapter_button() -> void:
	await _open_map()
	assert_false(map.has_node("UI/ResetChapterButton"), "nothing to reset: the map itself sends extra foes away")


# --- boss level ---

func test_the_boss_level_has_a_bigger_stop() -> void:
	await _open_map()
	for i in map.stops().size():
		assert_eq(map.stops()[i].is_boss(), i == _last(), "stop %d" % i)
	assert_gt(map.stops()[_last()].marker_scale(), map.stops()[1].marker_scale(), "both unselected")


func test_the_4_8_stop_wears_the_boss_marker() -> void:
	var four: Chapter = load(CHAPTER_FOUR_PATH)
	await _open_map("", four.levels[0])
	assert_eq(map.chapter, four)
	var index := four.index_of(SUPER_GUARD_LEVEL)
	assert_eq(index, 7, "4-8 is chapter 4's eighth level")
	if index < 0:
		return
	assert_eq(four.map_stops[index], SUPER_GUARD_STOP, "on from 4-7 along the descent")
	for i in map.stops().size():
		assert_eq(map.stops()[i].is_boss(), i == index, "a semi-boss is still a boss to the player: stop %d" % (i + 1))


func _title_screens() -> Array:
	return get_children().filter(func(node: Node) -> bool: return node is TitleScreen)


func test_map_key_returns_to_the_slot_screen() -> void:
	await _open_map()
	await _press(&"map")
	await wait_physics_frames(2)
	var titles := _title_screens()
	assert_eq(titles.size(), 1, "the slot screen replaced the map")
	for screen: Node in titles:
		screen.free()


func test_the_map_press_that_left_a_level_does_not_bounce_to_the_slot_screen() -> void:
	map = MapScene.instantiate()
	map.input_grace = 5.0
	add_child_autofree(map)
	await wait_physics_frames(2)
	await _press(&"map")
	await wait_physics_frames(2)
	assert_eq(_title_screens().size(), 0, "a map press inside the grace is ignored")
	assert_true(is_instance_valid(map) and map.is_inside_tree())
