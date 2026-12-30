# ABOUTME: Integration tests for the layout rules every level follows, chapter 1's difficulty, chapter 2's tiers,
# ABOUTME: chapter 3's forest, and chapter 4's mountain temple and the prison under it.
# Every level: its chapter's backdrop, the HUD, goal right of the spawn, fair enemy posts, near-end movers, the sky, foes
# drawn over an opened breakable wall's inside; a prison maze instead has the prison backdrop and its goal anywhere
# inside the rock that encloses it.
# Chapter 4's temple: hook trees to stand on and drop from, monks, and swings the Hook must make. Its prison: mazes drawn
# as grids, a guard post with room for three packs, lit lanterns, a lever beside its gate in the first maze and one far
# from its gate in the next, a way around every guard post and breakable wall (but the wall that hides a gate), a climb
# in every maze after the first, and extra packs that land on the floor.
extends GutTest

const CHAPTER_PATH := "res://resources/chapter_1.tres"
const CHAPTER_TWO_PATH := "res://resources/chapter_2.tres"
const CHAPTER_THREE_PATH := "res://resources/chapter_3.tres"
const CHAPTER_FOUR_PATH := "res://resources/chapter_4.tres"
## Every chapter, in play order.
const ALL_CHAPTERS := [CHAPTER_PATH, CHAPTER_TWO_PATH, CHAPTER_THREE_PATH, CHAPTER_FOUR_PATH]
## The chapters whose sky darkens from dusk into night; chapter 3's brightens from dawn into morning.
const NIGHT_CHAPTERS := [CHAPTER_PATH, CHAPTER_TWO_PATH]
## Chapter 2's tiers, by the y of a floor's top: roofs up high, the street, and cellars below it.
const ROOF_BELOW := 560.0
const STREET_FROM := 740.0
const STREET_TO := 780.0
const CELLAR_FROM := 1060.0
## A shaft Hopmaru can wall jump up: its two walls this far apart (between faces), facing each other this far.
const SHAFT_MIN_GAP := 96.0
const SHAFT_MAX_GAP := 128.0
const SHAFT_MIN_HEIGHT := 200.0
## Enemies are posted at least this far from the ends of their platform, so a knockback or a landing is survivable.
const MIN_EDGE_ROOM := 100.0

var chapter: Chapter


func before_each() -> void:
	chapter = load(CHAPTER_PATH)


## Every level of every chapter, in play order.
func _all_levels() -> PackedStringArray:
	return _levels_of(ALL_CHAPTERS)


func _levels_of(chapter_paths: Array) -> PackedStringArray:
	var paths := PackedStringArray()
	for chapter_path in chapter_paths:
		paths.append_array((load(chapter_path) as Chapter).levels)
	return paths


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


## Where an enemy fights from: where it stands, or for a rope ninja the bottom of his swing (a standing ninja's spot).
func _post_of(enemy: Enemy) -> Vector2:
	if enemy is RopeNinja:
		return (enemy as RopeNinja).anchor() + Vector2(0.0, (enemy.tuning as RopeNinjaTuning).rope_length)
	return enemy.position


## A prison maze's rock lies on the grid, so its rope ninjas' swings end at a standing ninja's height or up to this much
## higher (make_chapter4.py's grid_level holds them to it).
const GRID_SWING_SLACK := 32.0


## The platform an enemy stands on (a still one, or a moving one it rides), or under a rope ninja's swing; or null.
func _floor_of(level: Level, enemy: Enemy) -> Platform:
	var post := _post_of(enemy)
	var slack := GRID_SWING_SLACK if enemy is RopeNinja and not level.maze_rows.is_empty() else 0.0
	for platform in _platforms(level):
		var under := _top(platform) - (post.y + 16.0)
		if (is_equal_approx(under, 0.0) or (under > 0.0 and under <= slack)) \
				and post.x > _left(platform) and post.x < _right(platform):
			return platform
	return null


func test_shipped_chapter_one_has_six_levels_from_main_to_its_boss() -> void:
	var shipped: Chapter = load(CHAPTER_PATH)
	assert_eq(shipped.number, 1)
	assert_eq(shipped.levels.size(), 6)
	assert_eq(shipped.levels[0], "res://scenes/main.tscn")
	assert_eq(shipped.boss_level, shipped.levels[-1], "the boss waits at the end")
	for path in shipped.levels:
		assert_true(ResourceLoader.exists(path), "%s exists" % path)


func test_title_of_reads_each_level_title_without_playing_it() -> void:
	for path in _all_levels():
		var level: Level = load(path).instantiate()
		assert_eq(level.chapter.title_of(path), level.level_title, path)
		level.free()


func test_every_level_uses_its_chapter_s_backdrop_and_the_shared_hud() -> void:
	for path in _all_levels():
		var level := _open(path)
		# The prison's mazes and the Super Guard's pit lie under the temple, behind the prison backdrop (see the prison's
		# rules).
		var backdrop := PRISON_BACKDROP if _under_the_temple(path) else level.chapter.backdrop
		assert_eq(level.get_node("Backdrop").scene_file_path, backdrop, path)
		assert_eq(level.get_node("HUD").scene_file_path, "res://scenes/hud.tscn", path)


func test_goal_is_right_of_the_spawn_and_inside_the_camera() -> void:
	for path in _all_levels():
		if PRISON_LEVELS.has(path):
			continue  # a prison maze's goal may be anywhere in it: test_prison_levels_are_enclosed_in_prison_rock
		var level := _open(path)
		var camera: Camera2D = level.get_node("Player/Camera2D")
		assert_gt(level.goal.position.x, level.spawn_point.position.x + 1000.0, path)
		assert_lt(level.goal.position.x, float(camera.limit_right), path)
		var wall: Platform = level.get_node("WallRight")
		assert_almost_eq(float(camera.limit_right), _right(wall), 1.0, "%s: camera stops at the right wall" % path)


func test_pits_are_deadly_everywhere() -> void:
	for path in _all_levels():
		var level := _open(path)
		for platform in _platforms(level):
			assert_lt(_top(platform), level.kill_y, "%s: %s sits above the kill line" % [path, platform.name])


func test_enemies_stand_on_ground_away_from_its_edges() -> void:
	for path in _all_levels():
		var level := _open(path)
		for enemy in _enemies(level):
			var floor := _floor_of(level, enemy)
			assert_not_null(floor, "%s: %s stands on a platform" % [path, enemy.name])
			if floor == null:
				continue
			var room := minf(_post_of(enemy).x - _left(floor), _right(floor) - _post_of(enemy).x)
			assert_gte(room, MIN_EDGE_ROOM, "%s: %s has room either side" % [path, enemy.name])


func test_moving_platforms_start_at_their_near_end_and_move_along_one_axis() -> void:
	for path in _all_levels():
		var level := _open(path)
		for platform in _platforms(level):
			if platform.travel == Vector2.ZERO:
				continue
			var label := "%s: %s" % [path, platform.name]
			assert_true(platform.travel.x == 0.0 or platform.travel.y == 0.0, label + " moves along one axis")
			assert_gte(platform.travel.x, 0.0, label + " starts at its left end")
			assert_lte(platform.travel.y, 0.0, label + " starts at its bottom")


## The chapter's levels without its boss fights (its boss level and any semi-boss level), which have a boss instead of
## foes and platforms.
func _without_boss(of: Chapter) -> PackedStringArray:
	var paths := PackedStringArray()
	for path in of.levels:
		if not of.is_boss_fight(path):
			paths.append(path)
	return paths


func test_later_chapters_pace_their_foes_faster() -> void:
	var paces: Array[float] = []
	for path in ALL_CHAPTERS:
		paces.append((load(path) as Chapter).foe_pace)
	assert_eq(paces[0], 1.0, "chapter 1 foes keep their own timing")
	for i in range(1, paces.size()):
		assert_lt(paces[i], paces[i - 1], "chapter %d is quicker than chapter %d" % [i + 1, i])
		assert_gt(paces[i], 0.5, "but never twice as fast")


func test_a_level_paces_its_foes_by_its_chapter() -> void:
	for path in _levels_of([CHAPTER_TWO_PATH, CHAPTER_THREE_PATH, CHAPTER_FOUR_PATH]):
		var level := _open(path)
		var pace := level.chapter.foe_pace
		for enemy in _enemies(level):
			var base: EnemyTuning = load(_base_tuning_path(enemy))
			assert_almost_eq(enemy.brain.tuning.windup_time, base.windup_time * pace, 0.0001, "%s %s" % [path, enemy.name])
			if enemy is RopeNinja:
				assert_almost_eq((enemy as RopeNinja).ninja.tuning.hang_time,
					(base as RopeNinjaTuning).hang_time * pace, 0.0001, "%s %s" % [path, enemy.name])
		level.free()


func _base_tuning_path(enemy: Enemy) -> String:
	if enemy is RopeNinja:
		return "res://resources/rope_ninja_tuning.tres"
	if enemy is TempleMonk:
		return "res://resources/temple_monk_tuning.tres"
	if enemy.tuning.attack_kind == EnemyTuning.AttackKind.RANGED:
		return "res://resources/archer_tuning.tres"
	return "res://resources/samurai_tuning.tres"


func test_later_levels_never_have_fewer_enemies() -> void:
	var counts: Array[int] = []
	for path in _without_boss(chapter):
		counts.append(_enemies(_open(path)).size())
	for i in range(1, counts.size()):
		assert_gte(counts[i], counts[i - 1], "level %d has at least as many enemies as level %d: %s" % [i + 1, i, counts])
	assert_gt(counts[-1], counts[0] * 2, "the finale has more than twice the first level's enemies: %s" % [counts])


func test_no_later_level_has_fewer_moving_platforms_than_the_first() -> void:
	var paths := _without_boss(chapter)
	var first := _platforms(_open(paths[0])).filter(func(p: Platform) -> bool: return p.travel != Vector2.ZERO)
	for i in range(1, paths.size()):
		var moving := _platforms(_open(paths[i])).filter(func(p: Platform) -> bool: return p.travel != Vector2.ZERO)
		assert_gte(moving.size(), first.size(), "level %d" % (i + 1))


func test_the_sky_darkens_toward_night_level_after_level() -> void:
	var brightness: Array[float] = []
	for path in _levels_of(NIGHT_CHAPTERS):
		var tint: Color = _open(path).get_node("Backdrop").tint
		brightness.append(tint.get_luminance())
	for i in range(1, brightness.size()):
		assert_lt(brightness[i], brightness[i - 1], "level %d is darker than level %d" % [i + 1, i])


# --- chapter 2 ---

func _chapter_two() -> Chapter:
	return load(CHAPTER_TWO_PATH)


func _children_of_type(level: Level, script_class: Variant) -> Array:
	return level.get_children().filter(func(child: Node) -> bool: return is_instance_of(child, script_class))


func _still_platforms(level: Level) -> Array[Platform]:
	return _platforms(level).filter(func(p: Platform) -> bool: return p.travel == Vector2.ZERO)


## The still platform whose top is at y and that spans x, or null.
func _floor_at(level: Level, x: float, y: float) -> Platform:
	for platform in _still_platforms(level):
		if is_equal_approx(_top(platform), y) and x > _left(platform) and x < _right(platform):
			return platform
	return null


## Vertical stretches (y from, y to) covered by wall faces at x, merged where platforms stack on each other.
## side -1 collects faces looking left (a platform's left edge), 1 faces looking right (its right edge).
func _faces_at(level: Level, x: float, side: int) -> Array[Vector2]:
	var spans: Array[Vector2] = []
	for platform in _still_platforms(level):
		var edge := _right(platform) if side > 0 else _left(platform)
		if is_equal_approx(edge, x):
			spans.append(Vector2(_top(platform), _top(platform) + platform.size.y))
	spans.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var merged: Array[Vector2] = []
	for span in spans:
		if not merged.is_empty() and span.x <= merged[-1].y + 0.5:
			merged[-1].y = maxf(merged[-1].y, span.y)
		else:
			merged.append(span)
	return merged


## Tallest stretch over which a right-facing wall face and a left-facing one stand a climbable gap apart.
func _tallest_shaft(level: Level) -> float:
	var best := 0.0
	for left_wall in _still_platforms(level):
		var near := _right(left_wall)
		for right_wall in _still_platforms(level):
			var gap := _left(right_wall) - near
			if gap < SHAFT_MIN_GAP or gap > SHAFT_MAX_GAP:
				continue
			for a in _faces_at(level, near, 1):
				for b in _faces_at(level, _left(right_wall), -1):
					best = maxf(best, minf(a.y, b.y) - maxf(a.x, b.x))
	return best


func test_shipped_chapter_two_has_five_levels_ending_with_its_boss() -> void:
	var two := _chapter_two()
	assert_eq(two.number, 2)
	assert_eq(two.levels.size(), 5)
	assert_true(two.is_boss(two.levels[-1]), "the last level is the boss level")
	for path in two.levels:
		assert_true(ResourceLoader.exists(path), "%s exists" % path)
		assert_eq(_open(path).chapter, two, "%s belongs to chapter 2" % path)


func test_every_chapter_two_level_stacks_roofs_street_and_cellar() -> void:
	for path in _without_boss(_chapter_two()):
		var level := _open(path)
		var tops := _still_platforms(level).map(func(p: Platform) -> float: return _top(p))
		assert_true(tops.any(func(y: float) -> bool: return y < ROOF_BELOW), "%s has roofs" % path)
		assert_true(tops.any(func(y: float) -> bool: return y >= STREET_FROM and y <= STREET_TO), "%s has a street" % path)
		assert_true(tops.any(func(y: float) -> bool: return y >= CELLAR_FROM), "%s has a cellar" % path)


func test_every_chapter_two_level_has_a_wall_jump_shaft() -> void:
	for path in _without_boss(_chapter_two()):
		assert_gte(_tallest_shaft(_open(path)), SHAFT_MIN_HEIGHT, path)


func test_chapter_two_uses_every_hazard_and_mixes_them() -> void:
	var kinds := [Spikes, CrumblingFloor, SwingingLog, ShojiWall]
	var seen := {}
	var counts: Array[int] = []
	for path in _without_boss(_chapter_two()):
		var level := _open(path)
		var here := 0
		var total := 0
		for kind in kinds:
			var found := _children_of_type(level, kind).size()
			total += found
			if found > 0:
				here += 1
				seen[kind] = true
		assert_gte(here, 2, "%s mixes at least two kinds of hazard" % path)
		counts.append(total)
	assert_eq(seen.size(), kinds.size(), "every kind of hazard appears")
	for i in range(1, counts.size()):
		assert_gte(counts[i], counts[i - 1], "level %d has at least as many hazards as level %d: %s" % [i + 1, i, counts])


func test_chapter_two_never_has_fewer_enemies_level_after_level() -> void:
	var counts: Array[int] = []
	for path in _without_boss(_chapter_two()):
		counts.append(_enemies(_open(path)).size())
	for i in range(1, counts.size()):
		assert_gte(counts[i], counts[i - 1], "%s" % [counts])


func test_spikes_and_shoji_stand_on_a_floor() -> void:
	for path in _without_boss(_chapter_two()) + _without_boss(_chapter_four()):
		var level := _open(path)
		for spikes: Spikes in _children_of_type(level, Spikes):
			assert_not_null(_floor_at(level, spikes.position.x - spikes.width / 2.0 + 1.0, spikes.position.y), "%s: %s" % [path, spikes.name])
			assert_not_null(_floor_at(level, spikes.position.x + spikes.width / 2.0 - 1.0, spikes.position.y), "%s: %s" % [path, spikes.name])
		for shoji: ShojiWall in _children_of_type(level, ShojiWall):
			assert_not_null(_floor_at(level, shoji.position.x, shoji.position.y + shoji.size.y / 2.0), "%s: %s" % [path, shoji.name])


func test_logs_hang_from_a_ceiling_to_a_standing_ninja_s_height() -> void:
	for path in _without_boss(_chapter_two()) + _without_boss(_chapter_three()) + _without_boss(_chapter_four()):
		var level := _open(path)
		for swing: SwingingLog in _children_of_type(level, SwingingLog):
			var label := "%s: %s" % [path, swing.name]
			var hung_from := _still_platforms(level).filter(func(p: Platform) -> bool:
				return is_equal_approx(_top(p) + p.size.y, swing.position.y) \
					and swing.position.x > _left(p) and swing.position.x < _right(p))
			assert_eq(hung_from.size(), 1, label + " hangs from a ceiling")
			var hit := swing.log_node().get_node("CollisionShape2D") as CollisionShape2D
			var hit_y := swing.position.y + swing.rope_length + hit.position.y
			var floor := _floor_at(level, swing.position.x, hit_y + 16.0)
			assert_not_null(floor, label + " swings through a standing player's middle")


func test_crumbling_floors_bridge_a_gap_between_floors_at_their_height() -> void:
	for path in _chapter_two().levels + _chapter_three().levels + _chapter_four().levels:
		var level := _open(path)
		var planks := _children_of_type(level, CrumblingFloor)
		for plank: CrumblingFloor in planks:
			var top := plank.position.y - CrumblingFloor.HEIGHT / 2.0
			for x in [plank.position.x - plank.width / 2.0, plank.position.x + plank.width / 2.0]:
				var touches_floor := _floor_at(level, x - 1.0, top) != null or _floor_at(level, x + 1.0, top) != null
				var touches_plank := planks.any(func(other: CrumblingFloor) -> bool:
					return other != plank and absf(other.position.y - plank.position.y) < 0.5 \
						and absf(absf(other.position.x - plank.position.x) - (other.width + plank.width) / 2.0) < 0.5)
				assert_true(touches_floor or touches_plank, "%s: %s meets a floor or plank at x=%s" % [path, plank.name, x])


func test_extra_foes_fit_beside_their_originals_in_every_level() -> void:
	for path in _all_levels():
		if PRISON_LEVELS.has(path):
			continue  # guard levels bring packs instead: test_extra_packs_land_on_the_floor_inside_the_first_prison
		Progress.clear()
		for i in 20:
			Progress.add_extra_foe(path, 20)
		# One level at a time: levels share the world, so another level's walls would show up in the overlap check.
		var level: Level = load(path).instantiate()
		add_child(level)
		await wait_physics_frames(2)
		var extras := _enemies(level).filter(func(e: Enemy) -> bool: return String(e.name).ends_with("Extra"))
		var originals := _enemies(level).size() - extras.size()
		assert_eq(extras.size(), originals, "%s doubles its foes" % path)
		for extra: Enemy in extras:
			var original: Enemy = level.get_node(String(extra.name).trim_suffix("Extra"))
			var floor := _floor_of(level, extra)
			assert_not_null(floor, "%s %s stands on still ground" % [path, extra.name])
			assert_eq(floor, _floor_of(level, original), "%s %s shares its original's floor" % [path, extra.name])
			if floor:
				assert_gt(_post_of(extra).x - 16.0, _left(floor), "%s %s on the floor" % [path, extra.name])
				assert_lt(_post_of(extra).x + 16.0, _right(floor), "%s %s on the floor" % [path, extra.name])
			assert_false(_inside_world(extra), "%s %s is not inside a wall" % [path, extra.name])
		level.free()
	Progress.clear()


## True when the enemy's body overlaps level geometry other than the floor under its feet.
func _inside_world(enemy: Enemy) -> bool:
	var body: CollisionShape2D = enemy.get_node("CollisionShape2D")
	var query := PhysicsShapeQueryParameters2D.new()
	var shape := RectangleShape2D.new()
	shape.size = (body.shape as RectangleShape2D).size - Vector2(2, 2)
	query.shape = shape
	query.transform = body.global_transform
	query.collision_mask = Combat.WORLD_LAYER
	return not enemy.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


# --- chapter 3 ---

## A bamboo walkway is reachable from a bending bamboo when it lies under the top of the fling, high enough that a
## jump from the floor can't reach it, and starts close enough beside the stalk to steer onto while falling.
const FLING_STEER_REACH := 120.0
const PLAIN_JUMP_HEIGHT := 105.0
## Room a rope ninja's floor leaves on the near (left) side of his anchor: Hopmaru waits out the swing there.
const NINJA_WAIT_ROOM := 200.0


func _chapter_three() -> Chapter:
	return load(CHAPTER_THREE_PATH)


func test_shipped_chapter_three_is_the_bamboo_forest_with_seven_levels_ending_with_its_boss() -> void:
	var three := _chapter_three()
	assert_eq(three.number, 3)
	assert_eq(three.levels.size(), 7)
	assert_true(three.is_boss(three.levels[-1]), "the last level is the boss level")
	assert_eq(three.backdrop, "res://scenes/bamboo_backdrop.tscn")
	assert_eq(three.map_stops.size(), three.levels.size())
	for path in three.levels:
		assert_true(ResourceLoader.exists(path), "%s exists" % path)
		assert_eq(_open(path).chapter, three, "%s belongs to chapter 3" % path)
	var campaign: Campaign = load("res://resources/campaign.tres")
	assert_eq(campaign.chapters[2], three, "the campaign goes on into the forest")


func test_kagari_s_arena_fits_one_screen_between_its_gates() -> void:
	var level := _open(_chapter_three().boss_level)
	var zoom := (level.player.get_node("Camera2D") as Camera2D).zoom.x
	var arena := level.boss_arena
	var width := arena.exit_gate().world_rect().end.x - arena.entry_gate().world_rect().position.x
	var screen: float = ProjectSettings.get_setting("display/window/size/viewport_width") / zoom
	assert_lte(width, screen, "gate to gate, the arena fits on one screen at zoom %.1f" % zoom)
	var kagari := arena.boss() as CanopyHook
	assert_almost_eq(arena.fight_limit_bottom - kagari.floor_y, 80.0, 1.0,
		"during the fight the camera stops below the floor, with room for the boss bar, so the rings stay in view")


func test_kagari_s_arena_has_two_wide_ledges_one_jump_up_at_his_height_each_in_shuriken_range_of_a_wall() -> void:
	var level := _open(_chapter_three().boss_level)
	var arena := level.boss_arena
	var kagari := arena.boss() as CanopyHook
	var inner_left := arena.entry_gate().world_rect().end.x
	var inner_right := arena.exit_gate().world_rect().position.x
	var ledges := _platforms(level).filter(func(p: Platform) -> bool:
		return _left(p) > inner_left and _left(p) + p.size.x < inner_right and _top(p) < kagari.floor_y - 1.0)
	assert_eq(ledges.size(), 2, "two ledges in the arena")
	var reach := level.player.combat.shuriken_range - 40.0
	for ledge: Platform in ledges:
		assert_gte(ledge.size.x, 200.0, "%s is wide" % ledge.name)
		assert_lte(kagari.floor_y - _top(ledge), PLAIN_JUMP_HEIGHT - 10.0, "%s is one plain jump up" % ledge.name)
		assert_eq(_top(ledge) - 16.0, kagari.cling_y, "Kagari clings at the height of Hopmaru on %s" % ledge.name)
		var near_wall := inner_left if ledge.position.x < (inner_left + inner_right) / 2.0 else inner_right
		var gap := minf(absf(_left(ledge) - near_wall), absf(_left(ledge) + ledge.size.x - near_wall))
		assert_lte(gap + KagariBrain.HALF.x, reach, "%s is in shuriken range of its wall" % ledge.name)


func test_kagari_swings_from_three_rings_across_his_arena() -> void:
	var level := _open(_chapter_three().boss_level)
	var kagari := level.boss_arena.boss() as CanopyHook
	assert_eq(kagari.ring_paths.size(), 3)
	var xs: Array[float] = []
	for path in kagari.ring_paths:
		var ring := kagari.get_node(path) as HookRing
		assert_lt(ring.anchor().y, kagari.cling_y - 60.0, "%s hangs his rope down from above the ledges" % ring.name)
		xs.append(ring.anchor().x)
	xs.sort()
	assert_almost_eq(xs[1] - xs[0], xs[2] - xs[1], 1.0, "evenly spaced, so the arcs meet")


func test_the_forest_sky_brightens_toward_morning_level_after_level() -> void:
	var brightness: Array[float] = []
	for path in _chapter_three().levels:
		brightness.append((_open(path).get_node("Backdrop").tint as Color).get_luminance())
	for i in range(1, brightness.size()):
		assert_gt(brightness[i], brightness[i - 1], "level %d is brighter than level %d" % [i + 1, i])


func test_chapter_three_floors_are_moss_and_its_walkways_bamboo() -> void:
	for path in _chapter_three().levels:
		var level := _open(path)
		var styles := _still_platforms(level).map(func(p: Platform) -> Platform.Style: return p.style)
		assert_has(styles, Platform.Style.MOSS, path)
		assert_has(styles, Platform.Style.BAMBOO, path)


## A bamboo flings Hopmaru up beside a walkway on either side: true when platform p's near edge is in reach of x.
func _beside(p: Platform, x: float) -> bool:
	return (_left(p) > x and _left(p) - x <= FLING_STEER_REACH) or (_right(p) < x and x - _right(p) <= FLING_STEER_REACH)


func _edge_gap(p: Platform, x: float) -> float:
	return _left(p) - x if _left(p) > x else x - _right(p)


func test_every_bending_bamboo_stands_on_a_floor_and_flings_up_to_a_walkway() -> void:
	for path in _chapter_three().levels:
		var level := _open(path)
		var bamboos := _children_of_type(level, BendingBamboo)
		assert_gt(bamboos.size(), 0, "%s has a bending bamboo" % path)
		for bamboo: BendingBamboo in bamboos:
			var label := "%s: %s" % [path, bamboo.name]
			var floor := _floor_at(level, bamboo.position.x, bamboo.position.y)
			assert_not_null(floor, label + " stands on a floor")
			var top := bamboo.position.y - bamboo.height
			assert_lte(bamboo.height, PLAIN_JUMP_HEIGHT - 20.0, label + " is a jump up onto")
			var landings := _still_platforms(level).filter(func(p: Platform) -> bool:
				return _top(p) > top - bamboo.fling_height + 20.0 and _top(p) < bamboo.position.y - PLAIN_JUMP_HEIGHT \
					and _beside(p, bamboo.position.x))
			assert_gt(landings.size(), 0, label + " flings up beside a walkway out of a jump's reach")
			for landing: Platform in landings:
				assert_gt(_edge_gap(landing, bamboo.position.x), 26.0 + 12.0, label + " rises clear of the walkway's edge")


func test_rope_ninjas_swing_down_to_a_standing_ninja_s_height_with_room_to_wait() -> void:
	for path in _without_boss(_chapter_three()):
		var level := _open(path)
		var ninjas := _children_of_type(level, RopeNinja)
		assert_gt(ninjas.size(), 0, "%s has rope ninjas" % path)
		for ninja: RopeNinja in ninjas:
			var label := "%s: %s" % [path, ninja.name]
			var floor := _floor_of(level, ninja)
			assert_not_null(floor, label + " swings down over a floor")
			if floor:
				assert_gte(ninja.anchor().x - _left(floor), NINJA_WAIT_ROOM, label + " leaves room to wait out the swing")


func test_chapter_three_brings_more_rope_ninjas_and_never_fewer_enemies() -> void:
	var counts: Array[int] = []
	var ninjas: Array[int] = []
	for path in _without_boss(_chapter_three()):
		var level := _open(path)
		counts.append(_enemies(level).size())
		ninjas.append(_children_of_type(level, RopeNinja).size())
	for i in range(1, counts.size()):
		assert_gte(counts[i], counts[i - 1], "enemies %s" % [counts])
		assert_gte(ninjas[i], ninjas[i - 1], "rope ninjas %s" % [ninjas])
	assert_gt(ninjas[-1], ninjas[0], "the last level has more rope ninjas than the first: %s" % [ninjas])


# --- gates and chapter themes, from chapter 2 on ---

## A gate counts as guarded by foes posted within this far of it, sideways and up or down.
const GUARD_REACH := Vector2(480.0, 260.0)
const MIN_GUARDS := 2
## Gates of back-to-back levels sit at least this far apart in height: on another floor or tier.
const OTHER_FLOOR := 40.0


func test_every_gate_is_guarded_by_several_foes() -> void:
	for path in _without_boss(_chapter_two()) + _without_boss(_chapter_three()) + _without_boss(_chapter_four()):
		var level := _open(path)
		var gate := level.goal.global_position
		var guards := _enemies(level).filter(func(enemy: Enemy) -> bool:
			var offset := (_post_of(enemy) - gate).abs()
			return offset.x <= GUARD_REACH.x and offset.y <= GUARD_REACH.y)
		assert_gte(guards.size(), MIN_GUARDS, "%s: gate guarded by %s" % [path, guards.map(
			func(enemy: Enemy) -> String: return enemy.name)])


func test_back_to_back_gates_sit_on_different_floors() -> void:
	for chapter_levels in [_without_boss(_chapter_two()), _without_boss(_chapter_three()), _without_boss(_chapter_four())]:
		var heights: Array[float] = []
		for path in chapter_levels:
			heights.append(_open(path).goal.global_position.y)
		for i in range(1, heights.size()):
			assert_gt(absf(heights[i] - heights[i - 1]), OTHER_FLOOR, "%s and the level before: gates at %s" % [
				chapter_levels[i], heights])


func test_every_chapter_two_level_has_moving_platforms() -> void:
	for path in _without_boss(_chapter_two()):
		var moving := _platforms(_open(path)).filter(func(p: Platform) -> bool: return p.travel != Vector2.ZERO)
		assert_gt(moving.size(), 0, "%s: Tsukikage's chapter rides moving platforms" % path)


func test_every_chapter_three_level_swings_logs_among_other_obstacles() -> void:
	for path in _without_boss(_chapter_three()):
		var level := _open(path)
		assert_gt(_children_of_type(level, SwingingLog).size(), 0, "%s: a swinging log" % path)
		var others := _children_of_type(level, Spikes).size() + _children_of_type(level, CrumblingFloor).size()
		assert_gt(others, 0, "%s: spikes or crumbling planks too" % path)


# --- chapter 3's last levels: under the forest floor and up on high ground ---

## Root caves: cave floors this far or more below the forest floor (y 760).
const CAVE_BELOW := 1000.0
## High ground: still platforms with tops this high or higher, above the canopy walkways (y 480).
const HIGH_GROUND := 300.0
const DEEP_LEVELS := ["res://scenes/levels/level_3_5.tscn", "res://scenes/levels/level_3_6.tscn"]


func test_chapter_three_s_last_levels_go_both_underground_and_up_to_high_ground() -> void:
	for path in DEEP_LEVELS:
		var level := _open(path)
		var caves := _still_platforms(level).filter(func(p: Platform) -> bool:
			return p.style == Platform.Style.CAVE and _top(p) >= CAVE_BELOW)
		var heights := _still_platforms(level).filter(func(p: Platform) -> bool: return _top(p) <= HIGH_GROUND)
		assert_gt(caves.size(), 0, "%s: a root cave under the forest floor" % path)
		assert_gt(heights.size(), 0, "%s: high ground above the walkways" % path)


func test_the_last_level_s_gate_waits_in_a_tunnel_where_a_rope_ninja_swings() -> void:
	var level := _open(DEEP_LEVELS[-1])
	var gate := level.goal.global_position
	var floor := _floor_at(level, gate.x, gate.y + 56.0)
	assert_not_null(floor, "the gate stands on a floor")
	if floor:
		assert_eq(floor.style, Platform.Style.CAVE, "a cave floor")
		assert_gte(_top(floor), CAVE_BELOW, "under the forest floor")
	var tunnel_ninjas := _children_of_type(level, RopeNinja).filter(func(ninja: RopeNinja) -> bool:
		var under := _floor_of(level, ninja)
		return under != null and under.style == Platform.Style.CAVE and absf(ninja.anchor().x - gate.x) <= 600.0)
	assert_gt(tunnel_ninjas.size(), 0, "a rope ninja swings in the tunnel before the gate")


# --- chapter 4: the mountain temple ---

## Hopmaru's body is 32px wide: he stands on a floor until his center is this far past its edge, and lands once it is
## this far short of the next one.
const PLAYER_HALF_WIDTH := 16.0
## A swing the Hook must make is wider than the longest dash jump by at least this much, so no jump makes it by luck.
const HOOK_ONLY_MARGIN := 40.0
## A canopy is climbed onto from a floor beside it: no more than this far below its top, and this far to its side.
const CANOPY_HOP_HEIGHT := PLAIN_JUMP_HEIGHT - 20.0
const CANOPY_HOP_GAP := 64.0
const DT := 1.0 / 60.0
## Nothing solid sits this close above a hook tree's canopy, so Hopmaru can stand and jump on it.
const CANOPY_HEADROOM := 60.0
## Hopmaru's (and a foe's) center is this far above the floor under his feet.
const STANDING_HEIGHT := 16.0
## Points along a canopy checked for a drop, this far apart.
const CANOPY_STEP := 8.0
const LEVEL_PATH_PREFIX := "res://scenes/levels/"


## The widest gap Hopmaru clears without the Hook, from edge to edge, landing drop pixels lower than he took off (a
## negative drop is higher), worked out (and kept per drop) by stepping his real movement rules.
var _no_hook_gaps := {}


func _chapter_four() -> Chapter:
	return load(CHAPTER_FOUR_PATH)


## Chapter 4's temple levels, laid out left to right among hook trees: every level before the prison's.
func _temple_levels() -> PackedStringArray:
	var paths := PackedStringArray()
	for path in _chapter_four().levels:
		if not _under_the_temple(path):
			paths.append(path)
	return paths


## True for the prison under the temple: its mazes, and the Super Guard's pit at the bottom of it.
func _under_the_temple(path: String) -> bool:
	return PRISON_LEVELS.has(path) or _chapter_four().semi_boss_levels.has(path)


func _widest_gap_without_the_hook(drop: float) -> float:
	if not _no_hook_gaps.has(drop):
		var tuning := _player_tuning()
		var best := 0.0
		var last_jump_frame := ceili(maxf(tuning.coyote_time, tuning.dash_jump_window) / DT) + 1
		for jump_frame in range(0, last_jump_frame + 1):
			for air_dash_frame in range(-1, 120):
				best = maxf(best, _dash_flight(tuning, jump_frame, air_dash_frame, drop))
		_no_hook_gaps[drop] = best + 2.0 * PLAYER_HALF_WIDTH
	return _no_hook_gaps[drop]


## How far his center travels from the floor's edge (his last frame on it, ground dashing at full run) until he comes
## down drop pixels lower: jump on jump_frame (0 is on the floor, later is coyote time), air dash on air_dash_frame
## (-1 never), jump and right held throughout.
func _dash_flight(tuning: MovementTuning, jump_frame: int, air_dash_frame: int, drop: float) -> float:
	var motion := PlatformerMotion.new(tuning)
	var v := motion.step(Vector2(tuning.run_speed, 0.0), 1.0, jump_frame == 0, true, true, DT, true, 1.0)
	var x := 0.0
	var y := v.y * DT if jump_frame == 0 else 0.0
	for frame in range(1, 400):
		v = motion.step(v, 1.0, frame == jump_frame, true, false, DT, frame == air_dash_frame, 1.0)
		x += v.x * DT
		y += v.y * DT
		if v.y > 0.0 and y >= drop:
			break
	return x


func _player_tuning() -> MovementTuning:
	return load("res://resources/player_tuning.tres")


func _rect_of(platform: Platform) -> Rect2:
	return Rect2(_left(platform), _top(platform), platform.size.x, platform.size.y)


func _canopy_rect(tree: HookTree) -> Rect2:
	var span := tree.canopy_span()
	return Rect2(span.x, tree.canopy_top(), span.y - span.x, HookTree.CANOPY_THICKNESS)


## Every point the Hook swings from: hook rings and the trees' branch points.
func _hook_points(level: Level) -> Array[HookRing]:
	var points: Array[HookRing] = []
	for node in level.find_children("*", "HookRing", true, false):
		points.append(node as HookRing)
	return points


## Gaps the Hook must cross, heading right or left: from a still floor's edge to the nearest floor or canopy beyond it
## that way that lies no higher than a jump, when no dash jump clears it. Each is {"takeoff": Platform, "heading": 1
## (right) or -1 (left), "from": the edge on the floor's top, "to": the near edge on the landing's top}. A level's end
## floor, with only its wall beyond, has none that way.
func _hook_pits(level: Level) -> Array[Dictionary]:
	var landings: Array[Rect2] = []
	for platform in _still_platforms(level):
		landings.append(_rect_of(platform))
	for tree: HookTree in _children_of_type(level, HookTree):
		landings.append(_canopy_rect(tree))
	var pits: Array[Dictionary] = []
	for heading in [1, -1]:
		for takeoff in _still_platforms(level):
			var edge := _right(takeoff) if heading > 0 else _left(takeoff)
			var far := Vector2(INF, 0.0)
			var nearest := INF
			for rect in landings:
				var beyond := rect.end.x > edge if heading > 0 else rect.position.x < edge
				if rect.position.y <= _top(takeoff) - PLAIN_JUMP_HEIGHT or not beyond:
					continue
				var near := maxf(rect.position.x, edge) if heading > 0 else minf(rect.end.x, edge)
				if (near - edge) * heading < nearest:
					nearest = (near - edge) * heading
					far = Vector2(near, rect.position.y)
			if nearest != INF and nearest > _widest_gap_without_the_hook(far.y - _top(takeoff)):
				pits.append({"takeoff": takeoff, "heading": heading, "from": Vector2(edge, _top(takeoff)), "to": far})
	return pits


## The Hook gaps a level asks Hopmaru to cross: a level laid out left to right is played heading right, a prison maze
## (drawn as a grid) either way.
func _required_pits(level: Level) -> Array[Dictionary]:
	return _hook_pits(level).filter(func(pit: Dictionary) -> bool: return pit.heading == 1 or not level.maze_rows.is_empty())


## The hook points over a pit (or in reach behind its edge) and above its takeoff floor, in the order the pit is crossed.
func _points_over(level: Level, pit: Dictionary) -> Array[Vector2]:
	var from: Vector2 = pit.from
	var to: Vector2 = pit.to
	var heading: int = pit.heading
	var reach := _player_tuning().hook_reach
	var points: Array[Vector2] = []
	for ring in _hook_points(level):
		var at := ring.anchor()
		if (at.x - from.x) * heading > -reach and (to.x - at.x) * heading > 0.0 and at.y < from.y:
			points.append(at)
	points.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x * heading < b.x * heading)
	return points


## True when a still platform lies across the straight line between two points.
func _blocked(level: Level, from: Vector2, to: Vector2) -> bool:
	for platform in _still_platforms(level):
		var rect := _rect_of(platform)
		var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
		for i in corners.size():
			if Geometry2D.segment_intersects_segment(from, to, corners[i], corners[(i + 1) % corners.size()]) != null:
				return true
	return false


## True when Hopmaru, standing somewhere on the tree's canopy, has the foe in the Hook's reach and cone straight below
## him, in plain sight.
func _drops_on(level: Level, tree: HookTree, foe: Vector2) -> bool:
	var tuning := _player_tuning()
	var min_dot := cos(deg_to_rad(tuning.hook_cone_degrees))
	var span := tree.canopy_span()
	var x := span.x
	while x <= span.y:
		var from := Vector2(x, tree.canopy_top() - STANDING_HEIGHT)
		var offset := foe - from
		if offset.length() <= tuning.hook_reach and offset.normalized().dot(Vector2.DOWN) >= min_dot \
				and not _blocked(level, from, foe):
			return true
		x += CANOPY_STEP
	return false


## A still floor standing alone, its top at top, from left to right.
func _loose_floor(level: Level, left: float, right: float, top: float) -> Platform:
	var platform: Platform = load("res://scenes/platform.tscn").instantiate()
	platform.size = Vector2(right - left, 40.0)
	platform.position = Vector2((left + right) / 2.0, top + 20.0)
	level.add_child(platform)
	return platform


func test_hook_pits_finds_a_leftward_required_gap() -> void:
	# Heading left, from the right floor's left edge, across a 520px gap with a ring over it, onto the left floor.
	var level: Level = autofree(Level.new())
	_loose_floor(level, 0.0, 480.0, 600.0)
	var takeoff := _loose_floor(level, 1000.0, 1400.0, 600.0)
	var ring: HookRing = load("res://scenes/hook_ring.tscn").instantiate()
	ring.position = Vector2(740.0, 420.0)
	level.add_child(ring)
	var leftward := _hook_pits(level).filter(func(pit: Dictionary) -> bool: return pit.takeoff == takeoff)
	assert_eq(leftward.size(), 1, "the gap left of the right floor is one the Hook must cross")
	if leftward.is_empty():
		return
	var pit: Dictionary = leftward[0]
	assert_eq(pit.heading, -1, "it is crossed heading left")
	assert_eq(pit.from, Vector2(1000.0, 600.0), "from the right floor's left edge")
	assert_eq(pit.to, Vector2(480.0, 600.0), "to the left floor's right edge")
	assert_eq(_points_over(level, pit), [ring.anchor()] as Array[Vector2], "the ring hangs over it")


func test_hook_rings_and_trees_appear_only_in_3_7_and_chapter_4() -> void:
	var hook_boss := _chapter_three().boss_level
	assert_false(_hook_points(_open(hook_boss)).is_empty(), "3-7, where he learns the Hook, has rings to catch")
	for path in _levels_of([CHAPTER_PATH, CHAPTER_TWO_PATH, CHAPTER_THREE_PATH]):
		if path == hook_boss:
			continue
		var level := _open(path)
		assert_eq(_hook_points(level).size(), 0, "%s comes before the Hook: no hook rings" % path)
		assert_eq(level.find_children("*", "HookTree", true, false).size(), 0, "%s: no hook trees" % path)


func test_shipped_chapter_four_is_the_mountain_temple() -> void:
	var four := _chapter_four()
	assert_eq(four.number, 4)
	assert_eq(four.title, "Mountain Temple")
	assert_almost_eq(four.foe_pace, 0.65, 0.0001)
	assert_eq(four.backdrop, "res://scenes/temple_backdrop.tscn")
	assert_eq(four.boss_level, "", "no boss until he is designed together")
	assert_eq(four.map_stops.size(), four.levels.size())
	var built := PackedStringArray()
	for file in DirAccess.get_files_at(LEVEL_PATH_PREFIX):
		if file.begins_with("level_4_") and file.ends_with(".tscn"):
			built.append(LEVEL_PATH_PREFIX + file)
	built.sort()
	assert_gt(built.size(), 0, "chapter 4 has level scenes")
	assert_eq(four.levels, built, "its levels are the chapter 4 scenes that exist, in order")
	for path in four.levels:
		assert_eq(_open(path).chapter, four, "%s belongs to chapter 4" % path)
	var campaign: Campaign = load("res://resources/campaign.tres")
	assert_eq(campaign.chapters[-1], four, "the campaign climbs on to the temple")


func test_every_temple_level_has_hook_trees_monks_and_a_swing_to_make() -> void:
	for path in _temple_levels():
		var level := _open(path)
		assert_gt(_children_of_type(level, HookTree).size(), 0, "%s has a hook tree" % path)
		assert_gt(_children_of_type(level, TempleMonk).size(), 0, "%s has a temple monk" % path)
		var swings := _required_pits(level).filter(func(pit: Dictionary) -> bool: return not _points_over(level, pit).is_empty())
		assert_gt(swings.size(), 0, "%s: a gap wider than a dash jump that the Hook crosses" % path)


func test_every_chapter_four_level_mixes_its_foes_and_outnumbers_the_forest_s_first() -> void:
	var forest_first := _enemies(_open(_chapter_three().levels[0])).size()
	for path in _without_boss(_chapter_four()):
		var level := _open(path)
		var foes := _enemies(level)
		assert_gt(foes.size(), forest_first, "%s has more foes than 3-1" % path)
		var archers := foes.filter(func(e: Enemy) -> bool: return e.tuning.attack_kind == EnemyTuning.AttackKind.RANGED)
		var samurai := foes.filter(func(e: Enemy) -> bool:
			return not (e is RopeNinja or e is TempleMonk) and e.tuning.attack_kind == EnemyTuning.AttackKind.MELEE)
		assert_gt(samurai.size(), 0, "%s has samurai" % path)
		assert_gt(archers.size(), 0, "%s has archers" % path)
		assert_gt(_children_of_type(level, RopeNinja).size(), 0, "%s has rope ninjas" % path)


func test_every_hook_tree_stands_on_a_floor_with_its_canopy_clear_of_ceilings() -> void:
	for path in _chapter_four().levels:
		var level := _open(path)
		for tree: HookTree in _children_of_type(level, HookTree):
			var label := "%s: %s" % [path, tree.name]
			assert_not_null(_floor_at(level, tree.position.x, tree.position.y), label + " stands on a floor")
			var span := tree.canopy_span()
			var headroom := Rect2(span.x, tree.canopy_top() - CANOPY_HEADROOM, span.y - span.x, CANOPY_HEADROOM)
			for platform in _still_platforms(level):
				assert_false(headroom.intersects(_rect_of(platform)), "%s's canopy is clear of %s" % [label, platform.name])


func test_every_hook_tree_canopy_has_a_floor_to_hop_up_from() -> void:
	for path in _chapter_four().levels:
		var level := _open(path)
		for tree: HookTree in _children_of_type(level, HookTree):
			var canopy := _canopy_rect(tree)
			var perches := _still_platforms(level).filter(func(p: Platform) -> bool:
				var below := _top(p) - canopy.position.y
				var side_gap := maxf(_left(p) - canopy.end.x, canopy.position.x - _right(p))
				return below >= 0.0 and below <= CANOPY_HOP_HEIGHT and side_gap <= CANOPY_HOP_GAP)
			assert_gt(perches.size(), 0, "%s: %s's canopy is a hop up from a floor beside it" % [path, tree.name])


func test_the_dash_jump_reach_is_worked_out_from_his_real_moves() -> void:
	var tuning := _player_tuning()
	var plain := _dash_flight(tuning, 0, -1, 0.0)
	var level_reach := _widest_gap_without_the_hook(0.0)
	assert_almost_eq(plain, tuning.dash_speed * 2.0 * -tuning.jump_velocity / tuning.gravity, 12.0,
		"a plain dash jump flies at dash speed for a whole jump")
	assert_gt(level_reach, plain + 2.0 * PLAYER_HALF_WIDTH, "coyote time and the air dash carry him further")
	assert_gt(_widest_gap_without_the_hook(60.0), level_reach, "landing lower reaches further")
	assert_lt(_widest_gap_without_the_hook(-60.0), level_reach, "landing higher reaches less far")


func test_every_tree_canopy_overlooks_a_foe_it_can_drop_on() -> void:
	for path in _chapter_four().levels:
		var level := _open(path)
		for tree: HookTree in _children_of_type(level, HookTree):
			var below := _enemies(level).filter(func(e: Enemy) -> bool:
				return not (e is RopeNinja) and _drops_on(level, tree, e.position))
			assert_gt(below.size(), 0, "%s: %s overlooks a foe to drop on" % [path, tree.name])


func test_hook_points_are_spaced_for_a_swing() -> void:
	var reach := _player_tuning().hook_reach
	for path in _chapter_four().levels:
		var level := _open(path)
		for pit in _required_pits(level):
			var label := "%s: the gap past %s" % [path, (pit.takeoff as Platform).name]
			var gap: float = (pit.to.x - pit.from.x) * pit.heading
			var no_hook := _widest_gap_without_the_hook(pit.to.y - pit.from.y)
			assert_gte(gap, no_hook + HOOK_ONLY_MARGIN, "%s (%.0fpx) is clearly too wide for a dash jump (%.0fpx)" % [
				label, gap, no_hook])
			var points := _points_over(level, pit)
			assert_gt(points.size(), 0, label + " has a point to swing from")
			if points.is_empty():
				continue
			var takeoff: Vector2 = pit.from - Vector2(0.0, STANDING_HEIGHT)
			var nearest: float = points.map(func(p: Vector2) -> float: return p.distance_to(takeoff)).min()
			assert_lte(nearest, reach, label + ": a point in reach from the edge")
			for i in range(1, points.size()):
				assert_lte(points[i].distance_to(points[i - 1]), reach, "%s: %s to %s" % [label, points[i - 1], points[i]])
			var landing: Vector2 = pit.to - Vector2(0.0, STANDING_HEIGHT)
			assert_lte(points[-1].distance_to(landing), reach, label + ": the last point is in reach of the far side")


func test_chapter_four_floors_are_temple_stone_or_cave_and_the_prison_s_prison_stone_or_planks() -> void:
	var allowed := [Platform.Style.TEMPLE, Platform.Style.STONE, Platform.Style.CAVE]
	for path in _chapter_four().levels:
		var styles := [Platform.Style.PRISON, Platform.Style.PLANK] if _under_the_temple(path) else allowed
		for platform in _platforms(_open(path)):
			assert_has(styles, platform.style, "%s: %s" % [path, platform.name])


func test_chapter_four_never_has_fewer_enemies_level_after_level() -> void:
	var counts: Array[int] = []
	for path in _without_boss(_chapter_four()):
		counts.append(_enemies(_open(path)).size())
	assert_gt(counts.size(), 1, "chapter 4 has levels to compare")
	for i in range(1, counts.size()):
		assert_gte(counts[i], counts[i - 1], "level %d has at least as many enemies as level %d: %s" % [i + 1, i, counts])


# --- 4-2, the great stage ---

const GREAT_STAGE_PATH := "res://scenes/levels/level_4_2.tscn"


## The great stage, or null (with a failure) while it is not built and in chapter 4.
func _great_stage() -> Level:
	assert_has(_chapter_four().levels, GREAT_STAGE_PATH, "4-2 is in chapter 4")
	if not ResourceLoader.exists(GREAT_STAGE_PATH):
		fail_test("%s is not built" % GREAT_STAGE_PATH)
		return null
	return _open(GREAT_STAGE_PATH)


func test_the_great_stage_mixes_in_two_earlier_hazards() -> void:
	var level := _great_stage()
	if level == null:
		return
	var kinds := [SwingingLog, CrumblingFloor, Spikes].filter(func(kind: Variant) -> bool:
		return not _children_of_type(level, kind).is_empty())
	assert_gte(kinds.size(), 2, "at least two of logs, crumbling planks and spikes")


func test_the_great_stage_brings_more_foes_than_the_approach() -> void:
	var level := _great_stage()
	if level == null:
		return
	var approach := _enemies(_open(_chapter_four().levels[0])).size()
	assert_gt(_enemies(level).size(), approach, "more foes than 4-1's %d" % approach)


func test_the_great_stage_swings_ring_to_tree_to_ring_with_a_chained_hook() -> void:
	var level := _great_stage()
	if level == null:
		return
	var tree_points: Array[Vector2] = []
	for tree: HookTree in _children_of_type(level, HookTree):
		tree_points.append((tree.get_node("HookPoint") as HookRing).anchor())
	var route: Array[String] = []
	var chained := false
	var pits := _required_pits(level)
	pits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.from.x < b.from.x)
	for pit in pits:
		var points := _points_over(level, pit)
		chained = chained or points.size() > 1
		for point in points:
			route.append("tree" if tree_points.has(point) else "ring")
	assert_true(chained, "a gap is crossed by catching the next point mid-swing: %s" % [route])
	var first_ring := route.find("ring")
	var tree_after := route.find("tree", first_ring + 1) if first_ring >= 0 else -1
	var ring_after := route.find("ring", tree_after + 1) if tree_after >= 0 else -1
	assert_gt(ring_after, tree_after, "the swings go ring, then tree, then ring: %s" % [route])
	assert_gt(tree_after, first_ring, "the swings go ring, then tree, then ring: %s" % [route])


# --- 4-3, into the mountain ---

const INTO_THE_MOUNTAIN_PATH := "res://scenes/levels/level_4_3.tscn"
## The temple grounds' floor, and the bottom of the rock over the tunnels inside the mountain.
const TEMPLE_FLOOR := 760.0
const SLAB_BOTTOM := 800.0


## Into the mountain, or null (with a failure) while it is not built and in chapter 4.
func _into_the_mountain() -> Level:
	assert_has(_chapter_four().levels, INTO_THE_MOUNTAIN_PATH, "4-3 is in chapter 4")
	if not ResourceLoader.exists(INTO_THE_MOUNTAIN_PATH):
		fail_test("%s is not built" % INTO_THE_MOUNTAIN_PATH)
		return null
	return _open(INTO_THE_MOUNTAIN_PATH)


func test_four_three_goes_underground_and_swings_there() -> void:
	var level := _into_the_mountain()
	if level == null:
		return
	var tunnels := _still_platforms(level).filter(func(p: Platform) -> bool:
		return p.style == Platform.Style.CAVE and _top(p) > SLAB_BOTTOM)
	assert_gt(tunnels.size(), 0, "a cave floor below the rock over the tunnels")
	var tree_points: Array[HookRing] = []
	for tree: HookTree in _children_of_type(level, HookTree):
		tree_points.append(tree.get_node("HookPoint") as HookRing)
	var roof_rings := _hook_points(level).filter(func(ring: HookRing) -> bool:
		return not tree_points.has(ring) and ring.anchor().y > TEMPLE_FLOOR and is_zero_approx(ring.stalk_height))
	assert_gt(roof_rings.size(), 0, "a ring bolted in the cave roof, below the temple grounds")
	var anchors := roof_rings.map(func(ring: HookRing) -> Vector2: return ring.anchor())
	var underground_swings := _required_pits(level).filter(func(pit: Dictionary) -> bool:
		return tunnels.has(pit.takeoff) and _points_over(level, pit).any(func(at: Vector2) -> bool:
			return anchors.has(at)))
	assert_gt(underground_swings.size(), 0, "a gap in a tunnel floor that the Hook crosses by a roof ring")
	assert_lt(level.goal.global_position.y, SLAB_BOTTOM, "back up out of the tunnels before the gate")


func test_into_the_mountain_brings_more_foes_than_the_great_stage() -> void:
	var level := _into_the_mountain()
	if level == null:
		return
	var great_stage := _enemies(_open(GREAT_STAGE_PATH)).size()
	assert_gt(_enemies(level).size(), great_stage, "more foes than 4-2's %d" % great_stage)


# --- chapter 4's prison: mazes drawn as text grids ---

## The prison levels: the chapter 4 levels after 4-3, each a maze drawn as a text grid.
const PRISON_LEVELS := ["res://scenes/levels/level_4_4.tscn", "res://scenes/levels/level_4_5.tscn",
	"res://scenes/levels/level_4_6.tscn", "res://scenes/levels/level_4_7.tscn"]
## The first prison level, where the lever is taught.
const FIRST_PRISON_PATH := "res://scenes/levels/level_4_4.tscn"
## The second, deeper maze: its lever is far from its gate, and its gate hides behind a breakable wall.
const DEEPER_PRISON_PATH := "res://scenes/levels/level_4_5.tscn"
## The third maze, deeper and darker: two levers pulled in order, and the first ledge over a guard pack.
const DEEP_PRISON_PATH := "res://scenes/levels/level_4_6.tscn"
## How dark 4-6 is (the depths design's darkness for it).
const DEEP_PRISON_DARKNESS := 0.75
## The deepest and darkest maze, where the drop-and-swing is required: a pit the Hook alone leads out of.
const DEEPEST_PRISON_PATH := "res://scenes/levels/level_4_7.tscn"
const DEEPEST_PRISON_DARKNESS := 0.9
## The hint 4-7 shows where the drop-and-swing is first required.
const DROP_AND_SWING_HINT := "{move_down} + {hook} from above, {jump} then {move_up} + {hook} to get back up"
const PRISON_BACKDROP := "res://scenes/prison_backdrop.tscn"
## One grid character is a CELL x CELL square.
const CELL := 64.0
## One screen: the viewport, in pixels.
const SCREEN := Vector2(1280.0, 720.0)
## The main path has a lit lantern for every this many screens of maze, and one this close to the goal's foot.
const SCREENS_PER_LANTERN := 2.0
const GOAL_LIGHT := 160.0
## A goal's origin stands this far above the floor under it.
const GOAL_RISE := 56.0
## No two levers stand closer than a katana arc, so one swing never pulls two and every gate is seen opening.
const KATANA_ARC := 120.0
## A lever is mounted this far above the floor of its cell.
const LEVER_RISE := 32.0


## The maze's bounds: its grid's cells from the top-left.
func _maze_bounds(level: Level) -> Rect2:
	return Rect2(0.0, 0.0, level.maze_rows[0].length() * CELL, level.maze_rows.size() * CELL)


## True when solid prison rock (not a one-way ledge) covers point.
func _prison_rock_at(level: Level, point: Vector2) -> bool:
	return _platforms(level).any(func(p: Platform) -> bool:
		return p.style == Platform.Style.PRISON and not p.one_way and _rect_of(p).has_point(point))


## Everything solid a guard could stand in: rock and ledges, unbroken breakable walls and closed iron gates.
func _solid_rects(level: Level) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for platform in _platforms(level):
		rects.append(_rect_of(platform))
	for wall: BreakableWall in _children_of_type(level, BreakableWall):
		rects.append(Rect2(wall.global_position - wall.size / 2.0, wall.size))
	for gate: IronGate in _children_of_type(level, IronGate):
		rects.append(gate.world_rect())
	return rects


## The first pack's guards, as Level brings extra packs behind them: the pack of the first guard in the tree.
func _first_pack(level: Level) -> Array[PrisonGuard]:
	var guards: Array[PrisonGuard] = []
	guards.assign(_children_of_type(level, PrisonGuard))
	if guards.is_empty():
		return guards
	var first := guards[0].pack
	return guards.filter(func(guard: PrisonGuard) -> bool: return guard.pack == first)


## The open cells of a maze (anything but rock: a wall breaks and a gate opens), with the closed cells taken out.
func _open_cells(rows: PackedStringArray, closed: Dictionary) -> Dictionary:
	var cells := {}
	for row in rows.size():
		for col in rows[row].length():
			var cell := Vector2i(col, row)
			if rows[row][col] != "#" and not closed.has(cell):
				cells[cell] = true
	return cells


## True when the goal can still be reached from the start with the closed cells shut.
func _reaches_goal(rows: PackedStringArray, closed: Dictionary) -> bool:
	return _connected(_open_cells(rows, closed), _cell_of(rows, "S"), _cell_of(rows, "G"))


## Each guard post (a run of P along a row), as the cells it closes: its own and every open cell straight above them up
## to the rock, since a pack holds its corridor's whole height (shutting only the floor row would leave the rows over
## the guards' heads as a way "around" them).
func _guard_posts(rows: PackedStringArray) -> Array[Dictionary]:
	var posts: Array[Dictionary] = []
	for row in rows.size():
		var col := 0
		while col < rows[row].length():
			if rows[row][col] != "P":
				col += 1
				continue
			var post := {}
			while col < rows[row].length() and rows[row][col] == "P":
				var above := row
				while above >= 0 and rows[above][col] != "#":
					post[Vector2i(col, above)] = true
					above -= 1
				col += 1
			posts.append(post)
	return posts


## Each breakable wall (cells of B touching each other), as the cells it closes.
func _breakable_walls(rows: PackedStringArray) -> Array[Dictionary]:
	var walls: Array[Dictionary] = []
	var seen := {}
	for row in rows.size():
		for col in rows[row].length():
			var start := Vector2i(col, row)
			if rows[row][col] != "B" or seen.has(start):
				continue
			var wall := {start: true}
			var frontier: Array[Vector2i] = [start]
			while not frontier.is_empty():
				var cell: Vector2i = frontier.pop_back()
				for step in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var next: Vector2i = cell + step
					if next.y >= 0 and next.y < rows.size() and next.x >= 0 and next.x < rows[next.y].length() \
							and rows[next.y][next.x] == "B" and not wall.has(next):
						wall[next] = true
						frontier.append(next)
			seen.merge(wall)
			walls.append(wall)
	return walls


## The guard posts with no way around them: shut, they cut the start off from the goal.
func _unbypassed_posts(rows: PackedStringArray) -> Array[Dictionary]:
	return _guard_posts(rows).filter(func(post: Dictionary) -> bool: return not _reaches_goal(rows, post))


## The breakable walls with no way around them: shut, they cut the start off from the goal.
func _unbypassed_walls(rows: PackedStringArray) -> Array[Dictionary]:
	return _breakable_walls(rows).filter(func(wall: Dictionary) -> bool: return not _reaches_goal(rows, wall))


## The cells a breakable wall covers in its level's grid.
func _cells_of_wall(wall: BreakableWall) -> Dictionary:
	var cells := {}
	var top_left := Vector2i(((wall.position - wall.size / 2.0) / CELL).round())
	var span := Vector2i((wall.size / CELL).round())
	for col in span.x:
		for row in span.y:
			cells[top_left + Vector2i(col, row)] = true
	return cells


## The cells of a level's breakable walls that hide its gate: the gate stands behind such a wall, so there is no way
## around it by design.
func _gate_wall_cells(level: Level) -> Dictionary:
	var cells := {}
	for wall: BreakableWall in _children_of_type(level, BreakableWall):
		if wall.hides == &"gate":
			cells.merge(_cells_of_wall(wall))
	return cells


## The open cells the start reaches without climbing: walking sideways, dropping, and hopping up one cell off rock
## (onto a step); never further up a shaft, nor up onto a one-way ledge.
func _reach_without_climbing(rows: PackedStringArray) -> Dictionary:
	var cells := _open_cells(rows, {})
	var start := _cell_of(rows, "S")
	var seen := {start: true}
	var frontier: Array[Vector2i] = [start]
	while not frontier.is_empty():
		var cell: Vector2i = frontier.pop_back()
		var steps: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]
		if cell.y + 1 < rows.size() and rows[cell.y + 1][cell.x] == "#":
			steps.append(Vector2i.UP)  # standing on rock: a hop
		for step in steps:
			var next: Vector2i = cell + step
			if cells.has(next) and not seen.has(next):
				seen[next] = true
				frontier.append(next)
	return seen


## True when the goal can be reached, but only by climbing at some point: up a wall-jump shaft or one-way ledges.
func _needs_a_climb(rows: PackedStringArray) -> bool:
	return _reaches_goal(rows, {}) and not _reach_without_climbing(rows).has(_cell_of(rows, "G"))


## True when a walk through open cells (up, down, left, right) leads from one cell to the other.
func _connected(cells: Dictionary, from: Vector2i, to: Vector2i) -> bool:
	var seen := {from: true}
	var frontier: Array[Vector2i] = [from]
	while not frontier.is_empty():
		var cell: Vector2i = frontier.pop_back()
		if cell == to:
			return true
		for step in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + step
			if cells.has(next) and not seen.has(next):
				seen[next] = true
				frontier.append(next)
	return false


func _cell_of(rows: PackedStringArray, char: String) -> Vector2i:
	for row in rows.size():
		var col := rows[row].find(char)
		if col >= 0:
			return Vector2i(col, row)
	return Vector2i(-1, -1)


## A canvas item's z as drawn: its own z_index plus its parents' while each is relative to its parent.
func _drawn_z(item: CanvasItem) -> int:
	var z := 0
	var node: Node = item
	while node is CanvasItem:
		z += (node as CanvasItem).z_index
		if not (node as CanvasItem).z_as_relative:
			break
		node = node.get_parent()
	return z


func test_prison_levels_are_drawn_as_grids_under_the_prison_backdrop() -> void:
	for path in PRISON_LEVELS:
		assert_has(_chapter_four().levels, path, "%s is in chapter 4" % path)
		var level := _open(path)
		assert_false(level.maze_rows.is_empty(), "%s is drawn as a grid" % path)
		assert_eq(level.get_node("Backdrop").scene_file_path, PRISON_BACKDROP, path)
	for path in _chapter_four().levels:
		if not PRISON_LEVELS.has(path):
			assert_true(_open(path).maze_rows.is_empty(), "%s is a temple level, laid out left to right" % path)


func test_prison_ledges_are_planks_and_nothing_solid_is() -> void:
	# A one-way ledge never looks like the solid floor: every one is drawn as wooden planks, and no rock is.
	var ledges := 0
	for path in PRISON_LEVELS:
		for platform in _platforms(_open(path)):
			if platform.one_way:
				ledges += 1
				assert_eq(platform.style, Platform.Style.PLANK, "%s: %s is a one-way ledge" % [path, platform.name])
			else:
				assert_ne(platform.style, Platform.Style.PLANK, "%s: %s is solid" % [path, platform.name])
	assert_gt(ledges, 0, "the prison mazes have one-way ledges")


func test_prison_levels_are_enclosed_in_prison_rock() -> void:
	for path in PRISON_LEVELS:
		var level := _open(path)
		var rows := level.maze_rows
		var cols := rows[0].length()
		for col in cols:
			for row in [0, rows.size() - 1]:
				assert_true(_prison_rock_at(level, Vector2((col + 0.5) * CELL, (row + 0.5) * CELL)),
					"%s: prison rock at border cell %d,%d" % [path, col, row])
		for row in rows.size():
			for col in [0, cols - 1]:
				assert_true(_prison_rock_at(level, Vector2((col + 0.5) * CELL, (row + 0.5) * CELL)),
					"%s: prison rock at border cell %d,%d" % [path, col, row])
		var camera: Camera2D = level.get_node("Player/Camera2D")
		var limits := Rect2(camera.limit_left, camera.limit_top, camera.limit_right - camera.limit_left,
			camera.limit_bottom - camera.limit_top)
		assert_eq(limits, _maze_bounds(level), "%s: the camera keeps to the maze" % path)
		assert_true(limits.has_point(level.goal.global_position), "%s: the goal is inside the maze" % path)
		assert_gt(level.kill_y, _maze_bounds(level).end.y, "%s: the kill line is below the maze" % path)


func test_prison_levels_have_a_guard_post_with_room_for_three_packs() -> void:
	for path in PRISON_LEVELS:
		var level := _open(path)
		var pack := _first_pack(level)
		assert_eq(pack.size(), 3, "%s: a pack of three at the guard post" % path)
		if pack.is_empty():
			continue
		var facing := signf(pack[0].start_facing) if pack[0].start_facing != 0.0 else -1.0
		var last: PrisonGuard = pack[0]
		for guard in pack:
			if (guard.position.x - last.position.x) * facing < 0.0:
				last = guard
		var far_x := last.position.x - facing * 2.0 * Level.PACK_STRIDE
		var span := Rect2(minf(last.position.x, far_x) - PLAYER_HALF_WIDTH, last.position.y - STANDING_HEIGHT,
			absf(far_x - last.position.x) + 2.0 * PLAYER_HALF_WIDTH, 2.0 * STANDING_HEIGHT)
		var floor := _floor_at(level, last.position.x, last.position.y + STANDING_HEIGHT)
		assert_not_null(floor, "%s: the guard post has a still floor" % path)
		if floor:
			assert_true(_left(floor) <= span.position.x and span.end.x <= _right(floor),
				"%s: %s's floor runs on %.0fpx behind the pack (it spans %.0f..%.0f)" % [path, floor.name,
				2.0 * Level.PACK_STRIDE, _left(floor), _right(floor)])
		for rect in _solid_rects(level):
			assert_false(rect.intersects(span.grow(-1.0)), "%s: nothing solid behind the pack at guard height (%s)" % [
				path, rect])


func test_prison_levels_light_the_main_path() -> void:
	for path in PRISON_LEVELS:
		var level := _open(path)
		var lanterns := level.get_tree().get_nodes_in_group(&"lanterns").filter(func(node: Node) -> bool:
			return level.is_ancestor_of(node))
		var screens := _maze_bounds(level).get_area() / (SCREEN.x * SCREEN.y)
		assert_gte(float(lanterns.size()), screens / SCREENS_PER_LANTERN,
			"%s: a lantern per %d screens of maze (%.1f screens)" % [path, SCREENS_PER_LANTERN, screens])
		var goal_foot := level.goal.global_position + Vector2(0.0, GOAL_RISE)
		assert_true(lanterns.any(func(lantern: Node2D) -> bool:
			return lantern.global_position.distance_to(goal_foot) <= GOAL_LIGHT), "%s: a lantern lights the goal" % path)


func test_the_bypass_rules_catch_a_maze_that_is_one_bent_corridor() -> void:
	# One corridor, three rows tall, bent back on itself: the pack and the wall stand in the only way through.
	var through_a_pack := PackedStringArray(["##########", "#S.......#", "#........#", "#..PPP...#", "#######..#",
		"#........#", "#........#", "#G.......#", "##########"])
	var through_a_wall := PackedStringArray(["##########", "#S..B....#", "#...B....#", "#...B....#", "#######..#",
		"#........#", "#........#", "#G.......#", "##########"])
	assert_true(_reaches_goal(through_a_pack, {}), "the corridor leads to the goal")
	assert_eq(_unbypassed_posts(through_a_pack).size(), 1, "its pack can't be gone around")
	assert_eq(_unbypassed_walls(through_a_wall).size(), 1, "its wall can't be gone around")


func test_every_guard_post_in_a_prison_level_can_be_bypassed() -> void:
	for path in PRISON_LEVELS:
		var rows := _open(path).maze_rows
		assert_true(_reaches_goal(rows, {}), "%s: the goal is reachable" % path)
		assert_gt(_guard_posts(rows).size(), 0, "%s has a guard post" % path)
		assert_eq(_unbypassed_posts(rows), [] as Array[Dictionary], "%s: another way leads around every guard post" % path)


func test_every_breakable_wall_in_a_prison_level_can_be_bypassed() -> void:
	# A wall that hides the gate is the gate's door, so it is the one wall with no way around it: it must stand in the
	# only way to the gate.
	for path in PRISON_LEVELS:
		var level := _open(path)
		var rows := level.maze_rows
		assert_gt(_breakable_walls(rows).size(), 0, "%s has a breakable wall" % path)
		var gate_walls := _gate_wall_cells(level)
		var unbypassed := _unbypassed_walls(rows).filter(func(wall: Dictionary) -> bool:
			return not wall.keys().any(func(cell: Vector2i) -> bool: return gate_walls.has(cell)))
		assert_eq(unbypassed, [] as Array[Dictionary], "%s: another way leads around every breakable wall" % path)
		for wall: BreakableWall in _children_of_type(level, BreakableWall):
			if wall.hides != &"gate":
				continue
			var closed := _cells_of_wall(wall)
			closed.erase(_cell_of(rows, "G"))  # the wall's face reaches over the goal; shut only the wall itself
			assert_false(_reaches_goal(rows, closed), "%s: %s, hiding the gate, stands in the only way to it" % [
				path, wall.name])


func test_the_first_lever_sits_beside_its_gate() -> void:
	var level := _open(FIRST_PRISON_PATH)
	var levers := _children_of_type(level, Lever)
	assert_gt(levers.size(), 0, "4-4 teaches the lever")
	if levers.is_empty():
		return
	var lever: Lever = levers[0]
	var gate := lever.get_node_or_null(lever.gate) as IronGate
	assert_not_null(gate, "its lever opens a gate")
	if gate == null:
		return
	var camera: Camera2D = level.get_node("Player/Camera2D")
	var both := gate.world_rect().expand(lever.global_position)
	var view := SCREEN / camera.zoom
	assert_true(both.size.x <= view.x and both.size.y <= view.y,
		"the lever and its gate fit in one view (%s in %s)" % [both.size, view])


## Where a grid's levers stand: mounted at a slash's height over their cell's floor, as make_chapter4.py places them.
func _grid_lever_points(rows: PackedStringArray) -> Array[Vector2]:
	var points: Array[Vector2] = []
	for row in rows.size():
		for col in rows[row].length():
			if rows[row][col] == "L":
				points.append(Vector2((col + 0.5) * CELL, (row + 1) * CELL - LEVER_RISE))
	return points


## The pairs of levers (by index) closer than a katana arc, where one swing would pull both.
func _levers_too_close(points: Array[Vector2]) -> Array[Vector2i]:
	var pairs: Array[Vector2i] = []
	for i in points.size():
		for j in range(i + 1, points.size()):
			if points[i].distance_to(points[j]) < KATANA_ARC:
				pairs.append(Vector2i(i, j))
	return pairs


func test_the_lever_spacing_rule_catches_two_levers_within_a_katana_arc() -> void:
	var side_by_side := PackedStringArray(["##########", "#S.LL...G#", "##########"])
	var spaced := PackedStringArray(["##########", "#SL....LG#", "##########"])
	assert_eq(_levers_too_close(_grid_lever_points(side_by_side)), [Vector2i(0, 1)] as Array[Vector2i],
		"levers a cell apart are within one swing")
	assert_eq(_levers_too_close(_grid_lever_points(spaced)), [] as Array[Vector2i], "levers far apart are not")


func test_prison_levers_stand_a_katana_arc_apart() -> void:
	for path in PRISON_LEVELS:
		var levers := _children_of_type(_open(path), Lever)
		assert_gt(levers.size(), 0, "%s has a lever" % path)
		var points: Array[Vector2] = []
		for lever: Lever in levers:
			points.append(lever.global_position)
		assert_eq(_levers_too_close(points), [] as Array[Vector2i], "%s: no two levers within a katana arc" % path)


func test_every_prison_guard_belongs_to_a_named_pack() -> void:
	for path in PRISON_LEVELS:
		var guards := _children_of_type(_open(path), PrisonGuard)
		assert_gt(guards.size(), 0, "%s has guards" % path)
		for guard: PrisonGuard in guards:
			assert_ne(guard.pack, &"", "%s: %s has a pack" % [path, guard.name])


func test_prison_levels_hide_a_shortcut_behind_a_breakable_wall() -> void:
	for path in PRISON_LEVELS:
		var walls := _children_of_type(_open(path), BreakableWall).filter(func(wall: BreakableWall) -> bool:
			return wall.hides == &"shortcut")
		assert_gt(walls.size(), 0, "%s: a breakable wall opens a shortcut" % path)


## Every level's breakable walls, not only the prison's: a foe chasing Hopmaru into an opened wall's chamber stays
## drawn over its dark inside.
func test_foes_stay_visible_inside_every_opened_wall() -> void:
	var seen := 0
	for path in _all_levels():
		var level := _open(path)
		var walls := _children_of_type(level, BreakableWall)
		if path in PRISON_LEVELS:
			assert_gt(walls.size(), 0, "%s has a breakable wall" % path)
		seen += walls.size()
		var children := level.get_children()
		for wall: BreakableWall in walls:
			for i in BreakableWall.HITS_TO_BREAK:
				wall.take_strike(2, 1.0, &"slash")
			assert_true(wall.is_broken(), "%s: %s breaks" % [path, wall.name])
			var inside: CanvasItem = wall.get_node("Inside")
			assert_true(inside.is_visible_in_tree(), "%s: %s shows its dark inside" % [path, wall.name])
			for foe in _enemies(level):
				var over := _drawn_z(foe) > _drawn_z(inside) \
					or (_drawn_z(foe) == _drawn_z(inside) and children.find(foe) > children.find(wall))
				assert_true(over, "%s: %s draws over %s's inside" % [path, foe.name, wall.name])
	assert_gt(seen, 0, "the levels have breakable walls")


func test_extra_packs_land_on_the_floor_inside_every_prison() -> void:
	for path in PRISON_LEVELS:
		Progress.clear()
		for lost_run in 2:
			Progress.add_extra_foe(path, Level.MAX_EXTRA_PACKS)
		var level: Level = load(path).instantiate()
		add_child(level)
		await wait_physics_frames(2)
		var extras := _children_of_type(level, PrisonGuard).filter(func(guard: PrisonGuard) -> bool:
			return String(guard.pack).contains("+"))
		assert_eq(extras.size(), 2 * 3, "%s: two lost runs bring two more packs of three" % path)
		var bounds := _maze_bounds(level)
		for extra: PrisonGuard in extras:
			var foot := extra.position + Vector2(0.0, STANDING_HEIGHT)
			var floor := _floor_at(level, foot.x, foot.y)
			assert_not_null(floor, "%s: %s stands on a still floor" % [path, extra.name])
			if floor:
				assert_true(_left(floor) < foot.x - PLAYER_HALF_WIDTH and foot.x + PLAYER_HALF_WIDTH < _right(floor),
					"%s: %s stands wholly on %s" % [path, extra.name, floor.name])
			assert_true(bounds.grow(-CELL).has_point(extra.position), "%s: %s is inside the maze's enclosure" % [
				path, extra.name])
			assert_false(_inside_world(extra), "%s: %s is not inside rock" % [path, extra.name])
		level.free()
	Progress.clear()


func test_the_climb_rule_tells_a_climb_from_drops_and_hops() -> void:
	var only_drops := PackedStringArray(["########", "#S.....#", "#####..#", "#G.....#", "########"])
	var hop_a_step := PackedStringArray(["##########", "#........#", "#S...#..G#", "##########"])
	var up_onto_a_ledge := PackedStringArray(["##########", "#...G....#", "#...----.#", "#........#", "#S.......#",
		"##########"])
	var up_a_shaft := PackedStringArray(["##########", "#G.......#", "#######..#", "#.......##", "#S......##",
		"##########"])
	assert_false(_needs_a_climb(only_drops), "dropping down a shaft is no climb")
	assert_false(_needs_a_climb(hop_a_step), "hopping a one-cell step is no climb")
	assert_true(_needs_a_climb(up_onto_a_ledge), "jumping up onto a one-way ledge two cells up is a climb")
	assert_true(_needs_a_climb(up_a_shaft), "wall-jumping up a shaft is a climb")


func test_every_prison_level_after_the_first_makes_hopmaru_climb() -> void:
	# 4-4, the first and smallest maze, only goes down; every deeper maze also leads up at least once.
	for path in PRISON_LEVELS:
		if path == FIRST_PRISON_PATH:
			continue
		assert_true(_needs_a_climb(_open(path).maze_rows), "%s: the way to the gate climbs at least once" % path)


func test_four_five_pans_to_a_gate_out_of_view() -> void:
	var level := _open(DEEPER_PRISON_PATH)
	var camera: Camera2D = level.get_node("Player/Camera2D")
	var view := SCREEN / camera.zoom
	var far := _children_of_type(level, Lever).filter(func(lever: Lever) -> bool:
		var gate := lever.get_node_or_null(lever.gate) as IronGate
		if gate == null:
			return false
		var both := gate.world_rect().expand(lever.global_position)
		return both.size.x > view.x or both.size.y > view.y)
	assert_gt(far.size(), 0, "a lever and its gate do not fit in one view (%s), so the camera pans to the gate" % view)


func test_four_five_hides_its_gate_behind_a_breakable_wall() -> void:
	var level := _open(DEEPER_PRISON_PATH)
	var walls := _children_of_type(level, BreakableWall).filter(func(wall: BreakableWall) -> bool:
		return wall.hides == &"gate")
	assert_eq(walls.size(), 1, "one breakable wall hides the gate")
	if walls.is_empty():
		return
	var wall: BreakableWall = walls[0]
	assert_true(Rect2(wall.global_position - wall.size / 2.0, wall.size).has_point(level.goal.global_position),
		"the gate stands behind the wall's face, hidden until it breaks")
	assert_true(_reaches_goal(level.maze_rows, {}), "the gate is reachable once the wall breaks")


func test_the_prison_grows_darker_going_down() -> void:
	var darkness: Array[float] = []
	for path in PRISON_LEVELS:
		darkness.append(_open(path).darkness)
	for i in range(1, darkness.size()):
		assert_gt(darkness[i], darkness[i - 1], "%s is darker than %s: %s" % [PRISON_LEVELS[i], PRISON_LEVELS[i - 1],
			darkness])
	assert_almost_eq(_open(DEEP_PRISON_PATH).darkness, DEEP_PRISON_DARKNESS, 0.001, "4-6 is as dark as planned")
	assert_almost_eq(_open(DEEPEST_PRISON_PATH).darkness, DEEPEST_PRISON_DARKNESS, 0.001, "4-7 is as dark as planned")
	assert_eq(_open(DEEPEST_PRISON_PATH).darkness, darkness.max(), "4-7, the deepest maze, is the darkest: %s" % [darkness])


func test_four_six_has_two_levers_told_apart_by_their_marks() -> void:
	var levers := _children_of_type(_open(DEEP_PRISON_PATH), Lever)
	assert_eq(levers.size(), 2, "4-6 has two levers")
	if levers.size() != 2:
		return
	assert_ne(levers[0].mark, levers[1].mark, "their painted marks tell them apart")
	for lever: Lever in levers:
		var gate := lever.get_node_or_null(lever.gate) as IronGate
		assert_not_null(gate, "%s opens a gate" % lever.name)
		if gate:
			assert_eq(gate.mark, lever.mark, "%s's gate wears its mark" % lever.name)


## True when a still platform other than the one given lies across the straight line between two points.
func _blocked_except(level: Level, from: Vector2, to: Vector2, except: Platform) -> bool:
	for platform in _still_platforms(level):
		if platform == except:
			continue
		var rect := _rect_of(platform)
		var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
		for i in corners.size():
			if Geometry2D.segment_intersects_segment(from, to, corners[i], corners[(i + 1) % corners.size()]) != null:
				return true
	return false


## True when Hopmaru, standing somewhere on the ledge, has the foe in the Hook's reach and cone straight below him,
## seen through the ledge he stands on and past everything else.
func _hooks_down_from(level: Level, ledge: Platform, foe: Vector2) -> bool:
	var tuning := _player_tuning()
	var min_dot := cos(deg_to_rad(tuning.hook_cone_degrees))
	var x := _left(ledge) + PLAYER_HALF_WIDTH
	while x <= _right(ledge) - PLAYER_HALF_WIDTH:
		var from := Vector2(x, _top(ledge) - STANDING_HEIGHT)
		var offset := foe - from
		if offset.length() <= tuning.hook_reach and offset.normalized().dot(Vector2.DOWN) >= min_dot \
				and not _blocked_except(level, from, foe, ledge):
			return true
		x += CANOPY_STEP
	return false


## The rings Up + Hook catches from a spot, in reach and cone straight above it and in plain sight.
func _rings_above(level: Level, spot: Vector2) -> Array[HookRing]:
	var tuning := _player_tuning()
	var min_dot := cos(deg_to_rad(tuning.hook_cone_degrees))
	return _hook_points(level).filter(func(ring: HookRing) -> bool:
		var offset := ring.anchor() - spot
		return offset.length() <= tuning.hook_reach and offset.normalized().dot(Vector2.UP) >= min_dot \
			and not _blocked(level, spot, ring.anchor()))


func test_four_six_has_a_ledge_over_a_pack_and_a_ring_to_swing_back_up() -> void:
	# The drop-and-swing the Super Guard's fight asks for, offered here as one way past a pack: from a one-way ledge,
	# Down + Hook pulls Hopmaru onto a guard below; from there (a strike leaves him level with the guard), Up + Hook
	# catches a ring under the rock above.
	var level := _open(DEEP_PRISON_PATH)
	var ledges := _platforms(level).filter(func(platform: Platform) -> bool: return platform.one_way)
	assert_gt(ledges.size(), 0, "4-6 has a one-way ledge")
	var swings := 0
	for ledge: Platform in ledges:
		assert_true(ledge.is_in_group(Player.SEE_THROUGH_GROUP), "the Hook sees through %s" % ledge.name)
		for guard: PrisonGuard in _children_of_type(level, PrisonGuard):
			if _hooks_down_from(level, ledge, guard.position) and not _rings_above(level, guard.position).is_empty():
				swings += 1
	assert_gt(swings, 0, "from a ledge Down + Hook reaches a guard, and from beside him Up + Hook reaches a ring")


# --- 4-7: the pit the Hook alone leads out of ---

## How high Hopmaru gets up a pit's side without the Hook: a plain jump, or a jump off a guard's head (a guard stands as
## tall as he does) where a guard can stand: on a pack's floor.
const PIT_HOP := PLAIN_JUMP_HEIGHT + 2.0 * STANDING_HEIGHT
## What a grid cell stands on: rock, a one-way ledge, a breakable wall or floor block.
const GRID_FLOORS := "#-Bb"
## How many cells sideways a jump carries him at its height: a dash jump to its top (136px) and an air dash on (84px).
## A wall kick gives the air dash back, so the same reach follows a kick, either way.
const JUMP_REACH := 3
## How many columns he drifts sideways on the way down from a jump or kick (air speed 180px/s over a fall of half a
## second or more).
const FALL_DRIFT := 2
## A rock ceiling stops a kick chain up a wall only when it juts this many cells out from the wall: a kick's push and an
## air dash carry him about two cells (129px) along under it, round a shallower lip and up its face.
const OVERHANG_CELLS := 3


func _grid_at(rows: PackedStringArray, cell: Vector2i) -> String:
	if cell.y < 0 or cell.y >= rows.size() or cell.x < 0 or cell.x >= rows[cell.y].length():
		return "#"
	return rows[cell.y][cell.x]


## True when the cell is open (anything but rock: a gate rises and a wall breaks) and has a floor under it.
func _grid_stands(rows: PackedStringArray, cell: Vector2i) -> bool:
	return _grid_at(rows, cell) != "#" and GRID_FLOORS.contains(_grid_at(rows, cell + Vector2i.DOWN))


## The cells a guard pack can stand on: the floor each pack walks, along its row from its guards until the floor ends.
func _pack_floors(rows: PackedStringArray) -> Dictionary:
	var floors := {}
	for row in rows.size():
		for col in rows[row].length():
			if rows[row][col] != "P":
				continue
			floors[Vector2i(col, row)] = true
			for side in [-1, 1]:
				var cell := Vector2i(col + side, row)
				while _grid_stands(rows, cell):
					floors[cell] = true
					cell.x += side
	return floors


## The open cells from a cell sideways up to JUMP_REACH cells each way, until rock.
func _sideways(rows: PackedStringArray, cell: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = [cell]
	for side in [-1, 1]:
		for step in range(1, JUMP_REACH + 1):
			var next := cell + Vector2i(side * step, 0)
			if _grid_at(rows, next) == "#":
				break
			cells.append(next)
	return cells


## The cells a jump from a standing cell carries him to: up to hop cells straight up, and JUMP_REACH sideways at each
## height.
func _jump_reach(rows: PackedStringArray, from: Vector2i, hop: int) -> Array[Vector2i]:
	var reached: Array[Vector2i] = []
	for k in range(1, hop + 1):
		var up := from + Vector2i(0, -k)
		if _grid_at(rows, up) == "#":
			break
		reached.append_array(_sideways(rows, up))
	return reached


## The cells a kick chain up the wall on the given side of a cell reaches: kick, air dash back into the wall and kick
## again climbs it as high as it goes, with JUMP_REACH sideways at every height. A ceiling at least OVERHANG_CELLS deep
## stops the climb; round a shallower lip he climbs on up the lip's face. Where the wall ends he gets over its top.
func _climb(rows: PackedStringArray, from: Vector2i, side: int) -> Array[Vector2i]:
	var reached: Array[Vector2i] = []
	var cell := from
	var wall := side
	# Every step goes a row up, so the climb ends at the grid's top row at the latest.
	while _grid_at(rows, cell) != "#":
		reached.append_array(_sideways(rows, cell))
		var up := cell + Vector2i.UP
		if _grid_at(rows, up) == "#":
			var lip := 1
			while lip < OVERHANG_CELLS and _grid_at(rows, up - Vector2i(wall * lip, 0)) == "#" \
					and _grid_at(rows, cell - Vector2i(wall * lip, 0)) != "#":
				lip += 1
			if lip >= OVERHANG_CELLS or _grid_at(rows, cell - Vector2i(wall * lip, 0)) == "#":
				break
			cell = up - Vector2i(wall * lip, 0)
			continue
		if _grid_at(rows, up + Vector2i(wall, 0)) != "#":
			reached.append_array(_sideways(rows, up))
			break
		cell = up
	return reached


## The cells Hopmaru reaches from a cell without the Hook. On a floor he walks, and jumps (see _jump_reach): a plain
## jump, or off a guard's head on a pack's floor. Anywhere beside rock he climbs it by kick chains (see _climb). In the
## air he falls, straight or drifting a column per cell while FALL_DRIFT lasts, never down into a one-way ledge's cell
## (its slab is its top: he lands on it). Iron gates and breakable walls count as open.
func _reach_without_the_hook(rows: PackedStringArray, from: Vector2i) -> Dictionary:
	var packs := _pack_floors(rows)
	# Each cell reached, with the most drift he has left there.
	var seen := {from: FALL_DRIFT}
	var frontier: Array[Vector2i] = [from]
	while not frontier.is_empty():
		var cell: Vector2i = frontier.pop_back()
		var next: Array[Vector2i] = []
		var drift: Array[int] = []
		var launched: Array[Vector2i] = []
		if _grid_stands(rows, cell):
			next.append_array([cell + Vector2i.LEFT, cell + Vector2i.RIGHT])
			var jump := PIT_HOP if packs.has(cell) else PLAIN_JUMP_HEIGHT
			launched.append_array(_jump_reach(rows, cell, floori(jump / CELL)))
		else:
			next.append(cell + Vector2i.DOWN)
			if seen[cell] > 0:
				for side in [-1, 1]:
					if _grid_at(rows, cell + Vector2i(side, 0)) != "#":
						next.append(cell + Vector2i(side, 1))
		for side in [-1, 1]:
			if _grid_at(rows, cell + Vector2i(side, 0)) == "#":
				launched.append_array(_climb(rows, cell, side))
		for step in next:
			drift.append(FALL_DRIFT if _grid_stands(rows, cell) else seen[cell] - (0 if step.x == cell.x else 1))
		for step in launched:
			next.append(step)
			drift.append(FALL_DRIFT)
		for i in next.size():
			var step: Vector2i = next[i]
			if _grid_at(rows, step) == "#" or (step.y > cell.y and _grid_at(rows, step) == "-"):
				continue
			if not seen.has(step) or seen[step] < drift[i]:
				seen[step] = drift[i]
				frontier.append(step)
	return seen


## The pits of a grid: for each guard pack, the cells reached from it without the Hook, when they hold neither the start
## nor the goal. Each is {"cells": those cells, "pack": the pack's first cell}.
func _pits(rows: PackedStringArray) -> Array[Dictionary]:
	var pits: Array[Dictionary] = []
	for row in rows.size():
		for col in rows[row].length():
			if rows[row][col] != "P" or _grid_at(rows, Vector2i(col - 1, row)) == "P":
				continue
			var cells := _reach_without_the_hook(rows, Vector2i(col, row))
			if not cells.has(_cell_of(rows, "S")) and not cells.has(_cell_of(rows, "G")):
				pits.append({"cells": cells, "pack": Vector2i(col, row)})
	return pits


## Where Hopmaru stands in a cell: on its floor, centered.
func _standing_spot(cell: Vector2i) -> Vector2:
	return Vector2((cell.x + 0.5) * CELL, (cell.y + 1) * CELL - STANDING_HEIGHT)


## The rings that lead out of a pit, measured as the required Hook gaps are: Up + Hook catches one from a spot on the
## pit's floor (in reach, in the cone overhead and in plain sight), and it is in the Hook's reach of a spot to stand on
## outside the pit.
func _rings_out_of(level: Level, pit: Dictionary) -> Array[HookRing]:
	var rows := level.maze_rows
	var cells: Dictionary = pit.cells
	var reach := _player_tuning().hook_reach
	var out: Array[HookRing] = []
	for cell: Vector2i in cells:
		if not _grid_stands(rows, cell):
			continue
		for ring in _rings_above(level, _standing_spot(cell)):
			if out.has(ring):
				continue
			for row in rows.size():
				for col in rows[row].length():
					var landing := Vector2i(col, row)
					if not cells.has(landing) and _grid_stands(rows, landing) \
							and _standing_spot(landing).distance_to(ring.anchor()) <= reach and not out.has(ring):
						out.append(ring)
	return out


## The cells of each iron gate of a grid (a vertical run of I), in reading order of their top cells: the n-th lever in
## reading order opens the n-th gate.
func _grid_gates(rows: PackedStringArray) -> Array[Dictionary]:
	var gates: Array[Dictionary] = []
	for row in rows.size():
		for col in rows[row].length():
			if rows[row][col] != "I" or _grid_at(rows, Vector2i(col, row - 1)) == "I":
				continue
			var gate := {}
			var y := row
			while _grid_at(rows, Vector2i(col, y)) == "I":
				gate[Vector2i(col, y)] = true
				y += 1
			gates.append(gate)
	return gates


func _grid_levers(rows: PackedStringArray) -> Array[Vector2i]:
	var levers: Array[Vector2i] = []
	for row in rows.size():
		for col in rows[row].length():
			if rows[row][col] == "L":
				levers.append(Vector2i(col, row))
	return levers


## The cells a walk reaches from a cell through anything but rock and the closed cells, stepping every way but down into
## a one-way ledge cell, whose slab is its top (as tools/levels/maze_route.py walks a maze, without the Hook).
func _walk_reach(rows: PackedStringArray, from: Vector2i, closed: Dictionary) -> Dictionary:
	var seen := {from: true}
	var frontier: Array[Vector2i] = [from]
	while not frontier.is_empty():
		var cell: Vector2i = frontier.pop_back()
		for step in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + step
			if step == Vector2i.DOWN and _grid_at(rows, next) == "-":
				continue
			if _grid_at(rows, next) != "#" and not closed.has(next) and not seen.has(next):
				seen[next] = true
				frontier.append(next)
	return seen


## The levers (by reading-order index) the way to the goal needs: one whose gate, shut while every other stands open,
## cuts the start off from the goal or from a lever it needs.
func _needed_levers(rows: PackedStringArray) -> Array[int]:
	var levers := _grid_levers(rows)
	var gates := _grid_gates(rows)
	var needed: Array[int] = []
	var targets: Array[Vector2i] = [_cell_of(rows, "G")]
	var changed := true
	while changed:
		changed = false
		for i in mini(levers.size(), gates.size()):
			if needed.has(i):
				continue
			var reach := _walk_reach(rows, _cell_of(rows, "S"), gates[i])
			if targets.any(func(target: Vector2i) -> bool: return not reach.has(target)):
				needed.append(i)
				targets.append(levers[i])
				changed = true
	return needed


func test_the_pit_rule_tells_a_pit_from_a_room_he_can_climb_out_of() -> void:
	var three_deep := PackedStringArray(["##########", "#S......G#", "#........#", "###....###", "###....###",
		"###.PPP###", "##########"])
	var four_deep := PackedStringArray(["############", "#S........G#", "#..........#", "##........##",
		"##........##", "##........##", "##..PPP...##", "############"])
	var two_deep := PackedStringArray(["##########", "#S......G#", "#........#", "###....###", "###.PPP###",
		"##########"])
	var shaft := PackedStringArray(["##########", "#S......G#", "####..####", "####..####", "####..####",
		"####P.####", "##########"])
	var capped := PackedStringArray(["############", "#S........G#", "#..........#", "#..........#",
		"#####..#####", "#..........#", "#..........#", "#...PPP....#", "############"])
	var shallow_lip := PackedStringArray(["############", "#S........G#", "#..........#", "#..........#",
		"##........##", "#..........#", "#..........#", "#...PPP....#", "############"])
	assert_eq(_pits(three_deep).size(), 0, "kick, air dash, kick climbs a wall three cells tall")
	assert_eq(_pits(four_deep).size(), 0, "and one four cells tall: a straight wall is climbed however tall it is")
	assert_eq(_pits(two_deep).size(), 0, "two cells: a jump off a guard's head gets out")
	assert_eq(_pits(shaft).size(), 0, "a shaft is climbed by wall jumps")
	assert_eq(_pits(capped).size(), 1, "rock lips three cells deep over both walls stop the climbs: a pit")
	assert_eq(_pits(shallow_lip).size(), 0, "a lip one cell deep is climbed round and up its face")


func test_the_pit_rule_lets_guards_be_stepped_on_only_on_their_own_floor() -> void:
	# Rock lips over both walls stop the kick chains. In the opening between them a stair of one-way ledges leads up to
	# the west lip's top, its low step two cells over the floor: no jump reaches it, but one off a guard's head does.
	# Behind a notch, the pack keeps a floor of its own too far off.
	var top := ["#####################", "#S.................G#", "#...................#", "#######.......#######",
		"#......--...........#", "#........--.........#", "#..........--.......#"]
	var beside := PackedStringArray(top + ["#.............PPP...#", "#####################"])
	var apart := PackedStringArray(top + ["#................PPP#", "################.####", "#####################"])
	assert_eq(_pits(beside).size(), 0, "off the head of a guard under the stair he reaches it")
	assert_eq(_pits(apart).size(), 1, "with the pack behind the notch, the stair is out of reach")


func test_the_needed_lever_rule_follows_the_gates_back_from_the_goal() -> void:
	# Lever 0 opens the goal's gate (gate 0) but stands behind gate 1, whose lever 1 is out in the open; lever 2 opens
	# gate 2, on a side room nothing needs.
	var rows := PackedStringArray(["##############", "#L######..IG##", "#I######.#####", "#..S.L...L.I.#",
		"##############"])
	assert_eq(_needed_levers(rows), [0, 1] as Array[int], "the goal's lever, and the lever of the gate before it")


func test_4_7_has_a_pit_left_only_by_the_hook() -> void:
	# The Super Guard's loop, required once: the way on is down in a pit with a guard pack, its walls too tall to climb
	# without the Hook, and Up + Hook to a ring is the only way back out. A lever the goal needs is in it.
	var level := _open(DEEPEST_PRISON_PATH)
	var rows := level.maze_rows
	var pits := _pits(rows).filter(func(pit: Dictionary) -> bool: return not _rings_out_of(level, pit).is_empty())
	assert_gt(pits.size(), 0, "4-7 has a pit with a guard pack that a ring leads out of")
	var levers := _grid_levers(rows)
	var needed := _needed_levers(rows)
	var on_the_way := pits.filter(func(pit: Dictionary) -> bool:
		return needed.any(func(i: int) -> bool: return (pit.cells as Dictionary).has(levers[i])))
	assert_gt(on_the_way.size(), 0, "the full route goes through the pit: a lever the goal needs is in it")


func test_four_seven_has_ledges_over_two_packs_besides_its_pit() -> void:
	# Optional drop-and-swings: from a one-way ledge Down + Hook reaches a guard, and from his spot Up + Hook a ring.
	var level := _open(DEEPEST_PRISON_PATH)
	var pit_cells := {}
	for pit in _pits(level.maze_rows):
		pit_cells.merge(pit.cells)
	var ledges := _platforms(level).filter(func(platform: Platform) -> bool: return platform.one_way)
	var packs := {}
	for guard: PrisonGuard in _children_of_type(level, PrisonGuard):
		if pit_cells.has(Vector2i((guard.position / CELL).floor())) or _rings_above(level, guard.position).is_empty():
			continue
		if ledges.any(func(ledge: Platform) -> bool: return _hooks_down_from(level, ledge, guard.position)):
			packs[guard.pack] = true
	assert_gte(packs.size(), 2, "two packs outside the pit have a ledge over them and a ring beside: %s" % [packs.keys()])


func test_four_seven_shows_the_drop_and_swing_over_its_pit() -> void:
	var level := _open(DEEPEST_PRISON_PATH)
	var hints := _children_of_type(level, Label)
	assert_eq(hints.size(), 1, "4-7 shows one hint")
	if hints.size() != 1:
		return
	var hint: Label = hints[0]
	var text := hint.get_node_or_null("ControlText") as ControlText
	assert_not_null(text, "its text follows the device the player uses")
	if text:
		assert_eq(text.template, DROP_AND_SWING_HINT)
		assert_eq(hint.text, Controls.fill(DROP_AND_SWING_HINT), "filled in with the controls")
	var foot := Vector2(hint.position.x + hint.size.x / 2.0, hint.position.y + hint.size.y)
	var pit_guards := _children_of_type(level, PrisonGuard).filter(func(guard: PrisonGuard) -> bool:
		return _pits(level.maze_rows).any(func(pit: Dictionary) -> bool:
			return (pit.cells as Dictionary).has(Vector2i((guard.position / CELL).floor()))))
	var ledge := _floor_at(level, foot.x, foot.y)
	assert_true(ledge != null and ledge.one_way, "the hint stands on a one-way ledge")
	if ledge:
		assert_true(pit_guards.any(func(guard: PrisonGuard) -> bool: return _hooks_down_from(level, ledge, guard.position)),
			"over the pit's pack, where Down + Hook is first required")
