# ABOUTME: Integration tests for secret hearts: one per chapter, hidden in a chamber behind a breakable wall Hopmaru slashes
# ABOUTME: open; picking it up raises his max hearts for good, in every level, and it is gone once found.
extends GutTest

const ALL_CHAPTERS := ["res://resources/chapter_1.tres", "res://resources/chapter_2.tres",
	"res://resources/chapter_3.tres", "res://resources/chapter_4.tres"]
const MAIN_PATH := "res://scenes/main.tscn"
## The level holding chapter 1's secret heart.
const SECRET_LEVEL := "res://scenes/levels/level_1_4.tscn"

var opened: Array[Node] = []


func before_each() -> void:
	Progress.clear()
	opened.clear()


func after_each() -> void:
	for action in ["move_left", "move_right", "slash"]:
		Input.action_release(action)
	for node in opened:
		if is_instance_valid(node):
			node.free()
	Progress.clear()


func _open(path: String) -> Level:
	var level: Level = load(path).instantiate()
	add_child(level)
	opened.append(level)
	return level


func _of_type(level: Node, type: Variant) -> Array:
	return level.get_children().filter(func(child: Node) -> bool: return is_instance_of(child, type))


func _hearts(level: Level) -> Array:
	return _of_type(level, SecretHeart)


func _wall_rect(wall: BreakableWall) -> Rect2:
	return Rect2(wall.global_position - wall.size / 2.0, wall.size)


## Picks up the level's secret heart by putting Hopmaru on it.
func _grab_heart(level: Level) -> void:
	await wait_physics_frames(2)
	level.player.respawn_at(_hearts(level)[0].global_position)
	await wait_physics_frames(3)


# --- placement ---

func test_every_chapter_hides_exactly_one_secret_heart() -> void:
	for chapter_path in ALL_CHAPTERS:
		var chapter: Chapter = load(chapter_path)
		var count := 0
		for path in chapter.levels:
			var level := _open(path)
			count += _hearts(level).size()
			level.free()
		assert_eq(count, 1, "%s has one secret heart" % chapter_path)


func test_every_secret_heart_hides_behind_a_breakable_wall() -> void:
	for chapter_path in ALL_CHAPTERS:
		for path in (load(chapter_path) as Chapter).levels:
			var level := _open(path)
			for heart: SecretHeart in _hearts(level):
				var hidden := _of_type(level, BreakableWall).any(func(wall: BreakableWall) -> bool:
					return wall.hides == &"secret" and _wall_rect(wall).has_point(heart.global_position))
				assert_true(hidden, "%s: the heart is behind a breakable wall that hides a secret" % path)
			level.free()


# --- picking it up ---

func test_picking_up_the_heart_adds_a_full_heart() -> void:
	var level := _open(SECRET_LEVEL)
	var start_max := level.player.health.max_hp
	await _grab_heart(level)
	assert_eq(level.player.health.max_hp, start_max + 1)
	assert_eq(level.player.health.hp, start_max + 1)
	assert_eq(level.get_node("HUD/HealthBar").get_child_count(), start_max + 1)
	assert_eq(level.get_node("HUD/HealthBar").full_hearts(), start_max + 1)


func test_picking_up_the_heart_saves_it_and_says_so() -> void:
	var level := _open(SECRET_LEVEL)
	await _grab_heart(level)
	assert_true(Progress.progress.is_secret_found(SECRET_LEVEL))
	assert_eq(_hearts(level).size(), 0, "the heart is taken")
	var notice: Label = level.get_node("HUD/NoticeLabel")
	assert_true(notice.visible)
	assert_string_contains(notice.text, "Secret heart")


func test_a_found_heart_is_gone_from_its_level() -> void:
	Progress.mark_secret_found(SECRET_LEVEL)
	var level := _open(SECRET_LEVEL)
	await wait_physics_frames(1)
	assert_eq(_hearts(level).size(), 0)


func test_found_hearts_raise_max_hearts_in_every_level() -> void:
	var base := _open(MAIN_PATH)
	var start_max := base.player.health.max_hp
	base.free()
	Progress.mark_secret_found(SECRET_LEVEL)
	Progress.mark_secret_found("res://scenes/levels/level_2_1.tscn")
	var level := _open(MAIN_PATH)
	assert_eq(level.player.health.max_hp, start_max + 2)
	assert_eq(level.player.health.hp, start_max + 2)
	assert_eq(level.get_node("HUD/HealthBar").full_hearts(), start_max + 2)


# --- reaching it the way a player would ---

## A real key press and release, as the keyboard sends them.
func _tap_key(keycode: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await wait_physics_frames(2)


## Walks up to the level's secret wall, breaks it with two presses of J, then walks on into the chamber behind it.
func _break_in_and_walk_into_chamber(path: String, start: Vector2, action: StringName) -> Level:
	var level := _open(path)
	await wait_physics_frames(3)
	for enemy in _of_type(level, Enemy):
		enemy.free()
	var wall: BreakableWall = _of_type(level, BreakableWall).filter(
		func(found: BreakableWall) -> bool: return found.hides == &"secret")[0]
	level.player.respawn_at(start)
	await wait_physics_frames(10)
	Input.action_press(action)
	await wait_seconds(1.0)
	Input.action_release(action)
	assert_false(Progress.progress.is_secret_found(path), "the intact wall keeps him out")
	assert_false(wall.is_broken())
	await _tap_key(KEY_J)
	await wait_seconds(0.4)
	assert_eq(wall.hits_left(), 1, "the first slash lands")
	await _tap_key(KEY_J)
	await wait_seconds(0.4)
	assert_true(wall.is_broken(), "the second slash breaks it")
	Input.action_press(action)
	await wait_seconds(1.0)
	Input.action_release(action)
	return level


func test_chapter_one_s_heart_is_reached_by_breaking_into_the_rampart_from_the_street() -> void:
	var level := await _break_in_and_walk_into_chamber(SECRET_LEVEL, Vector2(760, 560), &"move_right")
	assert_true(Progress.progress.is_secret_found(SECRET_LEVEL))
	assert_eq(level.player.health.max_hp, level.player.combat.player_max_hp + 1)


func test_chapter_two_s_heart_is_reached_by_breaking_back_into_the_house_from_the_street() -> void:
	var path := "res://scenes/levels/level_2_1.tscn"
	await _break_in_and_walk_into_chamber(path, Vector2(1960, 720), &"move_left")
	assert_true(Progress.progress.is_secret_found(path))


func test_chapter_four_s_heart_is_reached_by_breaking_back_under_the_veranda_into_its_stone_pier() -> void:
	var path := "res://scenes/levels/level_4_2.tscn"
	assert_true(ResourceLoader.exists(path), "4-2 is built")
	if not ResourceLoader.exists(path):
		return
	await _break_in_and_walk_into_chamber(path, Vector2(4000, 644), &"move_left")
	assert_true(Progress.progress.is_secret_found(path))
