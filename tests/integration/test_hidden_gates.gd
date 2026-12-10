# ABOUTME: Integration tests for hidden gates: from chapter 2 on, 40-60% of a chapter's levels (boss levels aside) hide
# ABOUTME: their goal gate behind a cracked false wall (a hint a sharp eye can spot), drawn under its face until he enters.
extends GutTest

const FalseWallScene := preload("res://scenes/false_wall.tscn")
## Chapters whose levels follow the hidden gate rule (chapter 1 is the introduction). Every later chapter joins this
## list as soon as it has a level.
const GATE_RULE_CHAPTERS := ["res://resources/chapter_2.tres", "res://resources/chapter_3.tres",
	"res://resources/chapter_4.tres"]
## Chapters built a few levels at a time, and how many levels they will have. Until then their 40-60% share of hidden
## gates is not checked: 1 or 2 hidden gates among a first batch of 3 levels falls outside 40-60%, though it fits once
## all six are built (chapter 4: 4-1..4-3 first, then 4-4..4-6). Their walls are checked from the first level.
const SHARE_WAITS_FOR_LEVELS := {"res://resources/chapter_4.tres": 6}
const MIN_HIDDEN_SHARE := 0.4
const MAX_HIDDEN_SHARE := 0.6

var opened: Array[Node] = []


func after_each() -> void:
	for node in opened:
		if is_instance_valid(node):
			node.free()
	opened.clear()


func _wall(cracked: bool) -> FalseWall:
	var wall: FalseWall = FalseWallScene.instantiate()
	wall.size = Vector2(160, 120)
	wall.cracked = cracked
	add_child(wall)
	opened.append(wall)
	return wall


func _open(path: String) -> Level:
	var level: Level = load(path).instantiate()
	add_child(level)
	opened.append(level)
	return level


func _wall_rect(wall: FalseWall) -> Rect2:
	return Rect2(wall.global_position - wall.size / 2.0, wall.size)


## The false wall the level's goal stands inside, or null when the gate is in plain sight.
func _gate_wall(level: Level) -> FalseWall:
	for node in level.get_children():
		var wall := node as FalseWall
		if wall and _wall_rect(wall).has_point(level.goal.global_position):
			return wall
	return null


func _levels_without_boss(chapter_path: String) -> PackedStringArray:
	var chapter: Chapter = load(chapter_path)
	var paths := PackedStringArray()
	for path in chapter.levels:
		if path != chapter.boss_level:
			paths.append(path)
	return paths


# --- the hint ---

func test_a_cracked_false_wall_shows_hairline_cracks_inside_its_face() -> void:
	var wall := _wall(true)
	var lines := wall.crack_lines()
	assert_gt(lines.size(), 1, "a few cracks")
	var face := Rect2(-wall.size / 2.0, wall.size)
	for line in lines:
		assert_gt(line.size(), 1)
		for point in line:
			assert_true(face.grow(0.01).has_point(point), "crack point %s inside the face" % point)


func test_a_plain_false_wall_has_no_cracks() -> void:
	assert_eq(_wall(false).crack_lines().size(), 0)


func test_cracks_stay_put_from_frame_to_frame() -> void:
	var wall := _wall(true)
	assert_eq(wall.crack_lines(), wall.crack_lines())


# --- the chapter rule ---

## True while a chapter built in batches still has fewer levels than it will have (see SHARE_WAITS_FOR_LEVELS).
func _share_waits(chapter_path: String) -> bool:
	var chapter: Chapter = load(chapter_path)
	return chapter.levels.size() < SHARE_WAITS_FOR_LEVELS.get(chapter_path, 0)


func test_40_to_60_percent_of_each_chapter_s_levels_hide_their_gate() -> void:
	for chapter_path in GATE_RULE_CHAPTERS:
		if _share_waits(chapter_path):
			continue
		var paths := _levels_without_boss(chapter_path)
		var hidden := 0
		for path in paths:
			var level := _open(path)
			if _gate_wall(level):
				hidden += 1
			level.free()
		var share := float(hidden) / paths.size()
		assert_between(share, MIN_HIDDEN_SHARE, MAX_HIDDEN_SHARE, "%s hides %d of %d gates" % [chapter_path, hidden,
			paths.size()])


func test_every_hidden_gate_sits_behind_a_cracked_wall_and_under_its_face() -> void:
	for chapter_path in GATE_RULE_CHAPTERS:
		for path in _levels_without_boss(chapter_path):
			var level := _open(path)
			var wall := _gate_wall(level)
			if wall:
				assert_true(wall.cracked, "%s: a hint on the gate's wall" % path)
				assert_gt(level.goal.get_index(), wall.get_index(), "%s: drawn over the dark inside..." % path)
				assert_lt(level.goal.z_index, wall.z_index, "%s: ...and under the wall's face" % path)
				var gate_top := level.goal.global_position.y - 40.0
				var gate_bottom := level.goal.global_position.y + 40.0
				var rect := _wall_rect(wall)
				assert_true(rect.position.y <= gate_top and gate_bottom <= rect.end.y, "%s: the whole gate is hidden" % path)
			level.free()


func test_only_chapter_4_s_first_batch_skips_the_share() -> void:
	assert_false(_share_waits("res://resources/chapter_2.tres"), "chapter 2 is whole, so its share is checked")
	assert_false(_share_waits("res://resources/chapter_3.tres"), "chapter 3 is whole, so its share is checked")
	var four: Chapter = load("res://resources/chapter_4.tres")
	assert_eq(four.levels.size(), 3, "chapter 4 has its first batch, 4-1..4-3")
	assert_true(_share_waits("res://resources/chapter_4.tres"), "3 of its 6 levels, so its share waits")


func test_secret_heart_walls_stay_plain() -> void:
	for chapter_path in ["res://resources/chapter_1.tres"] + GATE_RULE_CHAPTERS:
		var chapter: Chapter = load(chapter_path)
		for path in chapter.levels:
			var level := _open(path)
			for node in level.get_children():
				var wall := node as FalseWall
				if wall and wall != _gate_wall(level):
					assert_false(wall.cracked, "%s: %s hides a secret, no hint" % [path, wall.name])
			level.free()
