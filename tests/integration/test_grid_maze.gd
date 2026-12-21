# ABOUTME: Integration tests for a prison maze generated from a text grid (tests/fixtures/grid_maze.tscn, written by
# ABOUTME: make_chapter4.py's grid_level): enclosing rock, camera, levers and gates, guard packs, walls before foes, ledges.
extends GutTest

const FIXTURE := "res://tests/fixtures/grid_maze.tscn"
const PRISON_BACKDROP := "res://scenes/prison_backdrop.tscn"
## One grid character is a CELL x CELL square.
const CELL := 64.0
## The kill line sits this far below the maze's bottom.
const KILL_DROP := 200.0
## A hook ring's art reaches this far above its center.
const RING_TOP := 8.0
## The chapter 4 levels written as coordinates, not grids.
const COORDINATE_LEVELS := ["res://scenes/levels/level_4_1.tscn", "res://scenes/levels/level_4_2.tscn",
	"res://scenes/levels/level_4_3.tscn"]

var level: Level


func before_each() -> void:
	Progress.clear()
	level = load(FIXTURE).instantiate()
	add_child_autofree(level)


func after_each() -> void:
	Progress.clear()


func _children_of(type: Variant) -> Array:
	return level.get_children().filter(func(child: Node) -> bool: return is_instance_of(child, type))


func _in_group(group: StringName) -> Array:
	return level.get_tree().get_nodes_in_group(group).filter(func(node: Node) -> bool: return level.is_ancestor_of(node))


func _bounds() -> Rect2:
	return Rect2(0.0, 0.0, level.maze_rows[0].length() * CELL, level.maze_rows.size() * CELL)


func _rock_at(point: Vector2) -> bool:
	return _children_of(Platform).any(func(platform: Platform) -> bool:
		return platform.style == Platform.Style.PRISON and not platform.one_way and platform.world_rect().has_point(point))


## The rects things stand on: platforms and (unbroken) breakable walls.
func _floor_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for platform: Platform in _children_of(Platform):
		rects.append(platform.world_rect())
	for wall: BreakableWall in _children_of(BreakableWall):
		rects.append(Rect2(wall.global_position - wall.size / 2.0, wall.size))
	return rects


func _stands_on_a_floor(foot: Vector2) -> bool:
	return _floor_rects().any(func(rect: Rect2) -> bool:
		return is_equal_approx(rect.position.y, foot.y) and rect.position.x <= foot.x and foot.x <= rect.end.x)


func test_the_level_carries_its_grid_rows() -> void:
	assert_eq(level.maze_rows.size(), 9)
	assert_eq(level.maze_rows[0], "#".repeat(24))
	assert_true(level.maze_rows[3].begins_with("#S"), "the start is drawn in the fourth row")


func test_coordinate_levels_carry_no_grid_rows() -> void:
	for path in COORDINATE_LEVELS:
		var coordinate: Level = load(path).instantiate()
		assert_true(coordinate.maze_rows.is_empty(), "%s is not drawn as a grid" % path)
		coordinate.free()


func test_prison_rock_encloses_the_maze_and_the_camera_keeps_to_it() -> void:
	var bounds := _bounds()
	var cols: int = level.maze_rows[0].length()
	var rows: int = level.maze_rows.size()
	for col in cols:
		for row in [0, rows - 1]:
			assert_true(_rock_at(Vector2((col + 0.5) * CELL, (row + 0.5) * CELL)), "rock at border cell %d,%d" % [col, row])
	for row in rows:
		for col in [0, cols - 1]:
			assert_true(_rock_at(Vector2((col + 0.5) * CELL, (row + 0.5) * CELL)), "rock at border cell %d,%d" % [col, row])
	var camera: Camera2D = level.player.get_node("Camera2D")
	assert_eq(Rect2(camera.limit_left, camera.limit_top, camera.limit_right - camera.limit_left,
		camera.limit_bottom - camera.limit_top), bounds, "the camera keeps to the maze")
	assert_eq(level.kill_y, bounds.end.y + KILL_DROP)


func test_it_is_dark_under_the_prison_backdrop() -> void:
	assert_almost_eq(level.darkness, 0.4, 0.001)
	assert_eq(level.get_node("Backdrop").scene_file_path, PRISON_BACKDROP)


func test_each_lever_opens_its_own_gate_and_shares_its_mark() -> void:
	var levers := _children_of(Lever)
	assert_eq(levers.size(), 1)
	for lever: Lever in levers:
		var gate := lever.get_node_or_null(lever.gate) as IronGate
		assert_not_null(gate, "%s points at an iron gate" % lever.name)
		if gate == null:
			continue
		assert_eq(gate.mark, lever.mark)
		var rect := gate.world_rect()
		assert_true(_rock_at(Vector2(rect.get_center().x, rect.position.y - 4.0)), "%s hangs from rock" % gate.name)
		assert_true(_stands_on_a_floor(Vector2(rect.get_center().x, rect.end.y)), "%s reaches the floor" % gate.name)
		assert_true(_stands_on_a_floor(lever.global_position + Vector2(0, 32)), "%s is at hitting height" % lever.name)


func test_every_guard_belongs_to_a_named_pack_in_line() -> void:
	var guards := _children_of(PrisonGuard)
	assert_eq(guards.size(), 3)
	for guard: PrisonGuard in guards:
		assert_ne(guard.pack, &"", "%s has a pack" % guard.name)
		assert_eq(guard.pack, guards[0].pack, "one run of P is one pack")
		assert_eq(guard.start_facing, 1.0)
	for i in range(1, guards.size()):
		assert_almost_eq(guards[i].global_position.x - guards[i - 1].global_position.x, PrisonGuard.GUARD_SPACING, 0.01)


func test_breakable_walls_come_before_every_foe() -> void:
	var children := level.get_children()
	var walls := _children_of(BreakableWall)
	var foes := _children_of(Enemy)
	assert_eq(walls.size(), 2)
	assert_gt(foes.size(), 0)
	var last_wall: int = walls.map(func(wall: Node) -> int: return children.find(wall)).max()
	var first_foe: int = foes.map(func(foe: Node) -> int: return children.find(foe)).min()
	assert_lt(last_wall, first_foe, "an opened wall's inside never draws over a foe walking through it")


func test_a_breakable_floor_block_is_drawn_as_one() -> void:
	var blocks := _children_of(BreakableWall).filter(func(wall: BreakableWall) -> bool: return wall.floor_block)
	assert_eq(blocks.size(), 1)
	assert_eq(blocks[0].size, Vector2(2 * CELL, CELL))


func test_a_ledge_is_one_way() -> void:
	var ledges := _children_of(Platform).filter(func(platform: Platform) -> bool: return platform.one_way)
	assert_eq(ledges.size(), 1)
	assert_eq(ledges[0].size, Vector2(6 * CELL, 16))


func test_a_ledge_lets_the_hook_see_through_it() -> void:
	var ledges := _children_of(Platform).filter(func(platform: Platform) -> bool: return platform.one_way)
	assert_eq(ledges.size(), 1)
	for ledge: Platform in ledges:
		assert_true(ledge.is_in_group(Player.SEE_THROUGH_GROUP), "Down + Hook from %s reaches a foe below" % ledge.name)
	for rock: Platform in _children_of(Platform).filter(func(platform: Platform) -> bool: return not platform.one_way):
		assert_false(rock.is_in_group(Player.SEE_THROUGH_GROUP), "%s is solid rock" % rock.name)


func test_foes_and_things_stand_on_their_floors() -> void:
	for foe: Enemy in _children_of(Enemy):
		if foe is RopeNinja:
			continue
		assert_true(_stands_on_a_floor(foe.global_position + Vector2(0, 16)), "%s stands on a floor" % foe.name)
	for path in ["SpawnPoint", "Goal"]:
		var thing: Node2D = level.get_node(path)
		var foot := thing.global_position + Vector2(0, 16 if path == "SpawnPoint" else 56)
		assert_true(_stands_on_a_floor(foot), "%s stands on a floor" % path)
	for lantern: Node2D in _in_group(&"lanterns"):
		assert_true(_stands_on_a_floor(lantern.global_position), "%s stands on a floor" % lantern.name)


func test_a_rope_ninja_hangs_from_the_rock_above() -> void:
	var ninjas := _children_of(RopeNinja)
	assert_eq(ninjas.size(), 1)
	var anchor: Vector2 = ninjas[0].anchor()
	assert_true(_rock_at(anchor + Vector2(0, -4)), "his rope is tied into the rock")
	assert_false(_rock_at(anchor + Vector2(0, 4)), "and hangs into the open below it")


func test_a_hook_ring_is_bolted_to_the_rock_above() -> void:
	var rings := _in_group(HookRing.GROUP)
	assert_eq(rings.size(), 1)
	var ring: HookRing = rings[0]
	var top := ring.global_position - Vector2(0, RING_TOP)
	assert_true(_rock_at(top + Vector2(0, -2)), "a bolt of rock reaches down to the ring's top")
	assert_false(_rock_at(top + Vector2(0, 2)), "the ring itself hangs clear")
