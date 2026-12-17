# ABOUTME: Integration tests for the breakable walls in every level: no false wall is left, each is solid, opens onto what
# ABOUTME: it hides (a gate or a secret heart) and hides it until broken; a fresh level restores it, and a pulled lever.
extends GutTest

const CAMPAIGN_PATH := "res://resources/campaign.tres"
const FALSE_WALL_SCRIPT := "res://scripts/false_wall.gd"
## A wall opens onto what it hides when that lies within its rect grown by this much.
const OPENS_ONTO := 96.0
## The levels whose gate hid behind a cracked false wall: each still hides it, now behind one breakable wall.
const GATE_LEVELS := ["res://scenes/levels/level_2_1.tscn", "res://scenes/levels/level_2_2.tscn",
	"res://scenes/levels/level_3_1.tscn", "res://scenes/levels/level_3_4.tscn", "res://scenes/levels/level_3_5.tscn",
	"res://scenes/levels/level_4_2.tscn"]
## The level and wall the reset tests break.
const RESET_LEVEL := "res://scenes/levels/level_4_2.tscn"
const RESET_WALL := "GateCliff"
## The level, lever and iron gate the lever reset tests pull and open.
const LEVER_LEVEL := "res://scenes/levels/level_4_4.tscn"
const RESET_LEVER := "Lever1"
const RESET_GATE := "Gate1"
## Physics frames to wait at most for a pulled lever's gate to finish rising and any camera pan to it to end.
const MAX_RISE_FRAMES := 240

var opened: Array[Node] = []


func before_each() -> void:
	Progress.clear()


func after_each() -> void:
	for node in opened:
		if is_instance_valid(node):
			node.free()
	opened.clear()
	Progress.clear()


func _level_paths() -> PackedStringArray:
	var paths := PackedStringArray()
	var campaign: Campaign = load(CAMPAIGN_PATH)
	for chapter in campaign.chapters:
		paths.append_array(chapter.levels)
	return paths


func _open(path: String) -> Level:
	var level: Level = load(path).instantiate()
	add_child(level)
	opened.append(level)
	level.restarted.connect(func(next: Level) -> void: opened.append(next))
	return level


func _walls(level: Level) -> Array[BreakableWall]:
	var found: Array[BreakableWall] = []
	for child in level.get_children():
		if child is BreakableWall:
			found.append(child)
	return found


func _rect(wall: BreakableWall) -> Rect2:
	return Rect2(wall.global_position - wall.size / 2.0, wall.size)


## What the wall hides: the level's goal for a gate, the secret heart behind it for a secret, else null.
func _hidden_thing(level: Level, wall: BreakableWall) -> Node2D:
	var area := _rect(wall).grow(OPENS_ONTO)
	if wall.hides == &"gate":
		return level.goal if area.has_point(level.goal.global_position) else null
	if wall.hides == &"secret":
		for child in level.get_children():
			if child is SecretHeart and area.has_point(child.global_position):
				return child
	return null


func _is_solid(wall: BreakableWall) -> bool:
	var shape: CollisionShape2D = wall.get_node("CollisionShape2D")
	return not shape.disabled and wall.collision_layer & Combat.WORLD_LAYER != 0 and not wall.is_broken()


# --- the retrofit ---

func test_no_level_has_a_false_wall_left() -> void:
	for path in _level_paths():
		var level := _open(path)
		for node in level.find_children("*", "", true, false):
			var script: Script = node.get_script()
			assert_false(script != null and script.resource_path == FALSE_WALL_SCRIPT,
				"%s: %s is still a false wall" % [path, node.name])
		level.free()
	assert_false(ResourceLoader.exists(FALSE_WALL_SCRIPT), "the false wall is retired")


func test_every_breakable_wall_opens_onto_what_it_hides() -> void:
	var seen := 0
	for path in _level_paths():
		var level := _open(path)
		for wall in _walls(level):
			seen += 1
			assert_has(BreakableWall.HIDDEN_THINGS, wall.hides, "%s: %s hides one of the known things" % [path, wall.name])
			if wall.hides == &"shortcut":
				continue
			assert_not_null(_hidden_thing(level, wall), "%s: %s opens onto its %s" % [path, wall.name, wall.hides])
		level.free()
	assert_gt(seen, 0, "the levels have breakable walls")


func test_the_levels_that_hid_a_gate_still_hide_it_behind_a_wall() -> void:
	for path in GATE_LEVELS:
		var level := _open(path)
		var gates := _walls(level).filter(func(wall: BreakableWall) -> bool: return wall.hides == &"gate")
		assert_eq(gates.size(), 1, "%s hides its gate behind one wall" % path)
		level.free()


func test_every_level_s_walls_start_solid() -> void:
	var seen := 0
	for path in _level_paths():
		var level := _open(path)
		for wall in _walls(level):
			seen += 1
			assert_true(_is_solid(wall), "%s: %s is solid until broken" % [path, wall.name])
		level.free()
	assert_gt(seen, 0, "the levels have breakable walls")


func test_a_wall_s_face_hides_what_is_behind_it_and_its_inside_sits_behind_hopmaru() -> void:
	var seen := 0
	for path in _level_paths():
		var level := _open(path)
		for wall in _walls(level):
			seen += 1
			var hidden := _hidden_thing(level, wall)
			if hidden:
				assert_gt(wall.z_index, hidden.z_index, "%s: %s's face is drawn over its %s" % [path, wall.name, wall.hides])
			assert_gt(wall.z_index, level.player.z_index, "%s: %s's face is drawn over Hopmaru" % [path, wall.name])
			var inside: ColorRect = wall.get_node("Inside")
			assert_eq(wall.z_index + inside.z_index, level.player.z_index, "%s: the inside shares his layer..." % path)
			assert_lt(wall.get_index(), level.player.get_index(), "%s: ...and comes before him, so it draws behind him" % path)
			assert_gt(wall.get_index(), level.get_node("Backdrop").get_index(), "%s: but in front of the backdrop" % path)
		level.free()
	assert_gt(seen, 0, "the levels have breakable walls")


# --- a fresh level ---

func _break_reset_wall(level: Level) -> void:
	await wait_physics_frames(2)
	var wall: BreakableWall = level.get_node(RESET_WALL)
	wall.take_strike(1, 1.0, &"dive_strike")
	await wait_physics_frames(2)
	assert_true(wall.is_broken(), "the wall is broken before the level starts over")
	assert_false(_is_solid(wall))


## The wall in the level that replaced the one opened first (which is freed by then).
func _fresh_wall() -> BreakableWall:
	assert_eq(opened.size(), 2, "a fresh level replaced the old one")
	var fresh: Level = opened[-1]
	return fresh.get_node(RESET_WALL)


func test_a_fresh_level_restores_a_broken_wall() -> void:
	var level := _open(RESET_LEVEL)
	await _break_reset_wall(level)
	level.restart()
	await wait_physics_frames(3)
	var wall := _fresh_wall()
	assert_false(wall.is_broken())
	assert_eq(wall.hits_left(), BreakableWall.HITS_TO_BREAK)
	assert_true(_is_solid(wall), "solid again")
	assert_true(wall.is_in_group("breakable_walls"))


func test_a_lost_run_restores_a_broken_wall() -> void:
	var level := _open(RESET_LEVEL)
	await _break_reset_wall(level)
	level.player.take_hit(level.player.health.max_hp, 1.0)
	await wait_physics_frames(3)
	var wall := _fresh_wall()
	assert_true(wall.get_parent().after_lost_run, "the run was lost")
	assert_false(wall.is_broken())
	assert_true(_is_solid(wall), "solid again")


func _pull_reset_lever(level: Level) -> void:
	await wait_physics_frames(2)
	var lever: Lever = level.get_node(RESET_LEVER)
	var gate: IronGate = level.get_node(RESET_GATE)
	lever.take_strike(2, 1.0, &"slash")
	for frame in MAX_RISE_FRAMES:
		if gate.is_open() and not level.is_holding():
			break
		await wait_physics_frames(1)
	await wait_physics_frames(2)
	assert_true(lever.is_pulled(), "the lever is pulled before the level starts over")
	assert_true(gate.is_open(), "its gate has risen before the level starts over")
	assert_true(gate.get_node("CollisionShape2D").disabled, "the risen gate no longer blocks")
	assert_false(level.is_holding(), "any pan to the gate is over")


## Asserts that the level that replaced the one opened first has its lever up and its gate shut and solid.
func _assert_fresh_lever_and_gate_reset() -> void:
	assert_eq(opened.size(), 2, "a fresh level replaced the old one")
	var fresh: Level = opened[-1]
	var lever: Lever = fresh.get_node(RESET_LEVER)
	var gate: IronGate = fresh.get_node(RESET_GATE)
	assert_false(lever.is_pulled(), "the lever is up again")
	assert_false(gate.is_open(), "the gate is shut again")
	assert_false(gate.get_node("CollisionShape2D").disabled, "the shut gate blocks again")


func test_a_fresh_level_restores_a_pulled_lever_and_its_shut_gate() -> void:
	var level := _open(LEVER_LEVEL)
	await _pull_reset_lever(level)
	level.restart()
	await wait_physics_frames(3)
	_assert_fresh_lever_and_gate_reset()


func test_a_lost_run_restores_a_pulled_lever_and_its_shut_gate() -> void:
	var level := _open(LEVER_LEVEL)
	await _pull_reset_lever(level)
	level.player.take_hit(level.player.health.max_hp, 1.0)
	await wait_physics_frames(3)
	assert_true(opened[-1].after_lost_run, "the run was lost")
	_assert_fresh_lever_and_gate_reset()
