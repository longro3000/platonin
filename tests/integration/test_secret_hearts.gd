# ABOUTME: Integration tests for secret hearts: one per chapter, hidden in a chamber behind a false wall Hopmaru can walk
# ABOUTME: through; picking it up raises his max hearts for good, in every level, and it is gone once found.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const FalseWallScene := preload("res://scenes/false_wall.tscn")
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
	for action in ["move_left", "move_right"]:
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


func _wall_rect(wall: FalseWall) -> Rect2:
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


func test_every_secret_heart_hides_behind_a_false_wall() -> void:
	for chapter_path in ALL_CHAPTERS:
		for path in (load(chapter_path) as Chapter).levels:
			var level := _open(path)
			for heart: SecretHeart in _hearts(level):
				var hidden := _of_type(level, FalseWall).any(
					func(wall: FalseWall) -> bool: return _wall_rect(wall).has_point(heart.global_position))
				assert_true(hidden, "%s: the heart is behind a false wall" % path)
			level.free()


func test_a_false_wall_is_drawn_in_front_of_hopmaru_and_its_dark_inside_behind_him() -> void:
	for path in [SECRET_LEVEL, "res://scenes/levels/level_2_1.tscn"]:
		var level := _open(path)
		var wall: FalseWall = _of_type(level, FalseWall)[0]
		assert_gt(wall.z_index, level.player.z_index)
		var inside: ColorRect = wall.get_node("Inside")
		assert_eq(wall.z_index + inside.z_index, level.player.z_index, "the inside shares his layer...")
		assert_lt(wall.get_index(), level.player.get_index(), "...and comes before him, so it draws behind him")
		assert_gt(wall.get_index(), level.get_node("Backdrop").get_index(), "but in front of the backdrop")
		level.free()


# --- the false wall ---

func _floor() -> void:
	var platform: Platform = PlatformScene.instantiate()
	platform.size = Vector2(1200, 40)
	platform.position = Vector2(0, 200)
	add_child(platform)
	opened.append(platform)


func _player_at(x: float) -> Player:
	var player: Player = PlayerScene.instantiate()
	player.position = Vector2(x, 164)
	add_child(player)
	opened.append(player)
	return player


func _wall_at(x: float) -> FalseWall:
	var wall: FalseWall = FalseWallScene.instantiate()
	wall.size = Vector2(96, 64)
	wall.position = Vector2(x, 148)
	add_child(wall)
	opened.append(wall)
	return wall


func test_hopmaru_walks_straight_through_a_false_wall() -> void:
	_floor()
	_wall_at(200)
	var player := _player_at(0)
	await wait_physics_frames(3)
	Input.action_press("move_right")
	await wait_seconds(1.2)
	assert_gt(player.global_position.x, 300.0)


func test_a_false_wall_fades_while_he_is_inside_and_comes_back_after() -> void:
	_floor()
	var wall := _wall_at(200)
	var player := _player_at(0)
	await wait_physics_frames(3)
	assert_false(wall.is_revealed())
	assert_eq(wall.modulate.a, 1.0)
	player.respawn_at(Vector2(200, 164))
	await wait_seconds(0.5)
	assert_true(wall.is_revealed())
	assert_lt(wall.modulate.a, 0.5)
	player.respawn_at(Vector2(-300, 164))
	await wait_seconds(0.5)
	assert_false(wall.is_revealed())
	assert_eq(wall.modulate.a, 1.0)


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

func _walk_into_chamber(path: String, start: Vector2, action: StringName) -> Level:
	var level := _open(path)
	await wait_physics_frames(3)
	for enemy in _of_type(level, Enemy):
		enemy.free()
	level.player.respawn_at(start)
	await wait_physics_frames(10)
	Input.action_press(action)
	await wait_seconds(1.5)
	Input.action_release(action)
	return level


func test_chapter_one_s_heart_is_reached_by_walking_into_the_rampart_from_the_street() -> void:
	var level := await _walk_into_chamber(SECRET_LEVEL, Vector2(760, 560), &"move_right")
	assert_true(Progress.progress.is_secret_found(SECRET_LEVEL))
	assert_eq(level.player.health.max_hp, level.player.combat.player_max_hp + 1)


func test_chapter_two_s_heart_is_reached_by_walking_back_into_the_house_from_the_street() -> void:
	var path := "res://scenes/levels/level_2_1.tscn"
	await _walk_into_chamber(path, Vector2(1960, 720), &"move_left")
	assert_true(Progress.progress.is_secret_found(path))


func test_chapter_four_s_heart_is_reached_by_walking_back_under_the_veranda_into_its_stone_pier() -> void:
	var path := "res://scenes/levels/level_4_2.tscn"
	assert_true(ResourceLoader.exists(path), "4-2 is built")
	if not ResourceLoader.exists(path):
		return
	await _walk_into_chamber(path, Vector2(4000, 644), &"move_left")
	assert_true(Progress.progress.is_secret_found(path))
