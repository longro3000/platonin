# ABOUTME: Integration tests for the layout rules every chapter 1 level follows: shared backdrop and HUD, a goal to the
# ABOUTME: right of the spawn, fair enemy posts, moving platforms that start at their near end, and rising difficulty.
extends GutTest

const CHAPTER_PATH := "res://resources/chapter_1.tres"
## Enemies are posted at least this far from the ends of their platform, so a knockback or a landing is survivable.
const MIN_EDGE_ROOM := 100.0

var chapter: Chapter


func before_each() -> void:
	chapter = load(CHAPTER_PATH)


func _open(path: String) -> Level:
	var level: Level = load(path).instantiate()
	add_child_autofree(level)
	return level


func _platforms(level: Level) -> Array[Platform]:
	var found: Array[Platform] = []
	for child in level.get_children():
		if child is Platform:
			found.append(child)
	return found


func _enemies(level: Level) -> Array[Enemy]:
	var found: Array[Enemy] = []
	for child in level.get_children():
		if child is Enemy:
			found.append(child)
	return found


func _top(platform: Platform) -> float:
	return platform.position.y - platform.size.y / 2.0


func _left(platform: Platform) -> float:
	return platform.position.x - platform.size.x / 2.0


func _right(platform: Platform) -> float:
	return platform.position.x + platform.size.x / 2.0


## The still platform an enemy stands on, or null.
func _floor_of(level: Level, enemy: Enemy) -> Platform:
	for platform in _platforms(level):
		if platform.travel == Vector2.ZERO and is_equal_approx(enemy.position.y + 16.0, _top(platform)) \
				and enemy.position.x > _left(platform) and enemy.position.x < _right(platform):
			return platform
	return null


func test_shipped_chapter_one_has_five_levels_starting_with_main() -> void:
	var shipped: Chapter = load(CHAPTER_PATH)
	assert_eq(shipped.number, 1)
	assert_eq(shipped.levels.size(), 5)
	assert_eq(shipped.levels[0], "res://scenes/main.tscn")
	for path in shipped.levels:
		assert_true(ResourceLoader.exists(path), "%s exists" % path)


func test_title_of_reads_each_level_title_without_playing_it() -> void:
	for path in chapter.levels:
		var level: Level = load(path).instantiate()
		assert_eq(chapter.title_of(path), level.level_title, path)
		level.free()


func test_every_level_uses_the_shared_backdrop_and_hud() -> void:
	for path in chapter.levels:
		var level := _open(path)
		assert_eq(level.get_node("Backdrop").scene_file_path, "res://scenes/backdrop.tscn", path)
		assert_eq(level.get_node("HUD").scene_file_path, "res://scenes/hud.tscn", path)


func test_goal_is_right_of_the_spawn_and_inside_the_camera() -> void:
	for path in chapter.levels:
		var level := _open(path)
		var camera: Camera2D = level.get_node("Player/Camera2D")
		assert_gt(level.goal.position.x, level.spawn_point.position.x + 1000.0, path)
		assert_lt(level.goal.position.x, float(camera.limit_right), path)
		var wall: Platform = level.get_node("WallRight")
		assert_almost_eq(float(camera.limit_right), _right(wall), 1.0, "%s: camera stops at the right wall" % path)


func test_pits_are_deadly_everywhere() -> void:
	for path in chapter.levels:
		var level := _open(path)
		for platform in _platforms(level):
			assert_lt(_top(platform), level.kill_y, "%s: %s sits above the kill line" % [path, platform.name])


func test_enemies_stand_on_still_ground_away_from_its_edges() -> void:
	for path in chapter.levels:
		var level := _open(path)
		for enemy in _enemies(level):
			var floor := _floor_of(level, enemy)
			assert_not_null(floor, "%s: %s stands on a still platform" % [path, enemy.name])
			if floor == null:
				continue
			var room := minf(enemy.position.x - _left(floor), _right(floor) - enemy.position.x)
			assert_gte(room, MIN_EDGE_ROOM, "%s: %s has room either side" % [path, enemy.name])


func test_moving_platforms_start_at_their_near_end_and_move_along_one_axis() -> void:
	for path in chapter.levels:
		var level := _open(path)
		for platform in _platforms(level):
			if platform.travel == Vector2.ZERO:
				continue
			var label := "%s: %s" % [path, platform.name]
			assert_true(platform.travel.x == 0.0 or platform.travel.y == 0.0, label + " moves along one axis")
			assert_gte(platform.travel.x, 0.0, label + " starts at its left end")
			assert_lte(platform.travel.y, 0.0, label + " starts at its bottom")


func test_later_levels_never_have_fewer_enemies() -> void:
	var counts: Array[int] = []
	for path in chapter.levels:
		counts.append(_enemies(_open(path)).size())
	for i in range(1, counts.size()):
		assert_gte(counts[i], counts[i - 1], "level %d has at least as many enemies as level %d: %s" % [i + 1, i, counts])
	assert_gt(counts[-1], counts[0] * 2, "the finale has more than twice the first level's enemies: %s" % [counts])


func test_no_later_level_has_fewer_moving_platforms_than_the_first() -> void:
	var first := _platforms(_open(chapter.levels[0])).filter(func(p: Platform) -> bool: return p.travel != Vector2.ZERO)
	for i in range(1, chapter.levels.size()):
		var moving := _platforms(_open(chapter.levels[i])).filter(func(p: Platform) -> bool: return p.travel != Vector2.ZERO)
		assert_gte(moving.size(), first.size(), "level %d" % (i + 1))


func test_the_sky_darkens_toward_night_as_the_chapter_goes_on() -> void:
	var brightness: Array[float] = []
	for path in chapter.levels:
		var tint: Color = _open(path).get_node("Backdrop").tint
		brightness.append(tint.get_luminance())
	for i in range(1, brightness.size()):
		assert_lt(brightness[i], brightness[i - 1], "level %d is darker than level %d" % [i + 1, i])
