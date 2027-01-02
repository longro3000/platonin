# ABOUTME: Integration tests for the scenery: the ninja village backdrop in the main level and the bamboo forest's backdrop.
# ABOUTME: Covers sky, parallax depth ordering, platform styles, and decorations that never block the player.
extends GutTest

const MainScene := preload("res://scenes/main.tscn")

var level: Level


func before_each() -> void:
	level = MainScene.instantiate()
	add_child_autofree(level)


func test_sky_sits_behind_the_world() -> void:
	var sky_layer: CanvasLayer = level.get_node("Backdrop/SkyLayer")
	assert_lt(sky_layer.layer, 0)
	assert_true(sky_layer.get_node("Sky") is TextureRect)


func test_backdrop_and_hud_come_from_the_shared_scenes() -> void:
	assert_eq(level.get_node("Backdrop").scene_file_path, "res://scenes/backdrop.tscn")
	assert_eq(level.get_node("HUD").scene_file_path, "res://scenes/hud.tscn")


func test_backdrop_tint_colors_the_sky_and_parallax_layers() -> void:
	var backdrop: Backdrop = load("res://scenes/backdrop.tscn").instantiate()
	backdrop.tint = Color(0.5, 0.6, 0.9)
	add_child_autofree(backdrop)
	assert_eq(backdrop.get_node("SkyLayer/Sky").modulate, backdrop.tint)
	assert_eq(backdrop.get_node("Mountains").modulate, backdrop.tint)
	assert_eq(backdrop.get_node("Village").modulate, backdrop.tint)


func test_the_bamboo_backdrop_tints_its_sky_and_every_layer() -> void:
	var backdrop: Backdrop = load("res://scenes/bamboo_backdrop.tscn").instantiate()
	backdrop.tint = Color(0.9, 0.95, 0.8)
	add_child_autofree(backdrop)
	assert_eq(backdrop.get_node("SkyLayer/Sky").modulate, backdrop.tint)
	var layers := backdrop.get_children().filter(func(child: Node) -> bool: return child is Parallax2D)
	assert_gte(layers.size(), 3, "hills, far grove and near grove")
	for layer: Parallax2D in layers:
		assert_eq(layer.modulate, backdrop.tint, layer.name)


func test_the_bamboo_backdrop_layers_scroll_slower_the_further_back_they_are() -> void:
	var backdrop: Backdrop = load("res://scenes/bamboo_backdrop.tscn").instantiate()
	add_child_autofree(backdrop)
	var hills: Parallax2D = backdrop.get_node("Hills")
	var far: Parallax2D = backdrop.get_node("GroveFar")
	var near: Parallax2D = backdrop.get_node("GroveNear")
	assert_lt(hills.scroll_scale.x, far.scroll_scale.x)
	assert_lt(far.scroll_scale.x, near.scroll_scale.x)
	assert_lt(near.scroll_scale.x, 1.0)
	var screen_width: float = ProjectSettings.get_setting("display/window/size/viewport_width")
	for layer: Parallax2D in [hills, far, near]:
		assert_gte(layer.repeat_size.x * layer.repeat_times / 2.0, screen_width, "%s covers the screen" % layer.name)


func test_far_layers_scroll_slower_than_near_layers() -> void:
	var mountains: Parallax2D = level.get_node("Backdrop/Mountains")
	var village: Parallax2D = level.get_node("Backdrop/Village")
	assert_lt(mountains.scroll_scale.x, village.scroll_scale.x)
	assert_lt(village.scroll_scale.x, 1.0)


func test_parallax_layers_repeat_so_they_never_run_out() -> void:
	for layer_name in ["Mountains", "Village"]:
		var layer: Parallax2D = level.get_node("Backdrop/" + layer_name)
		assert_gt(layer.repeat_size.x, 0.0, "%s should repeat horizontally" % layer_name)


func test_parallax_copies_cover_the_screen_on_both_sides() -> void:
	# repeat_times copies are spread evenly to both sides of the original.
	var screen_width: float = ProjectSettings.get_setting("display/window/size/viewport_width")
	for layer_name in ["Mountains", "Village"]:
		var layer: Parallax2D = level.get_node("Backdrop/" + layer_name)
		var reach_each_side := layer.repeat_size.x * layer.repeat_times / 2.0
		assert_gte(reach_each_side, screen_width, "%s runs out before the screen edge" % layer_name)


func test_ledges_are_wooden_and_walls_are_stone() -> void:
	assert_eq(level.get_node("LedgeLow").style, Platform.Style.WOOD)
	assert_eq(level.get_node("LedgeHigh").style, Platform.Style.WOOD)
	assert_eq(level.get_node("WallLeft").style, Platform.Style.STONE)
	assert_eq(level.get_node("WallRight").style, Platform.Style.STONE)
	assert_eq(level.get_node("GroundA").style, Platform.Style.GROUND)


func test_level_has_flickering_stone_lanterns() -> void:
	var lanterns := level.get_tree().get_nodes_in_group("lanterns")
	assert_gt(lanterns.size(), 0)
	for lantern in lanterns:
		assert_true(lantern is AnimatedSprite2D)
		assert_true(lantern.is_playing(), "%s should flicker" % lantern.name)


func test_decorations_never_collide() -> void:
	for node in level.get_tree().get_nodes_in_group("lanterns"):
		assert_false(node is CollisionObject2D)
		# A stone lantern's only collision object is the Hurtbox a slash lights it through: never solid, and off
		# while it burns, so a lit lantern stops nothing, not even a shuriken.
		for part: CollisionObject2D in node.find_children("*", "CollisionObject2D"):
			assert_true(part is Area2D, "%s/%s must not block movement" % [node.name, part.name])
			assert_eq(part.collision_layer & Combat.WORLD_LAYER, 0,
				"%s/%s is not on the world layer" % [node.name, part.name])
			if node.is_lit():
				assert_false((part as Area2D).monitorable, "%s is lit, so nothing hits it" % node.name)


func test_camera_is_zoomed_in_by_half() -> void:
	var camera: Camera2D = level.get_node("Player/Camera2D")
	assert_eq(camera.zoom, Vector2(1.5, 1.5))


func test_level_has_training_dummies_on_the_route() -> void:
	var dummies := level.get_tree().get_nodes_in_group("dummies")
	assert_gte(dummies.size(), 2)


func test_level_has_a_samurai_and_an_archer() -> void:
	var kinds := []
	for enemy in LevelFoes.enemies(level.get_tree()):
		kinds.append(enemy.tuning.attack_kind)
	assert_eq(kinds.count(EnemyTuning.AttackKind.MELEE), 1, "one samurai")
	assert_eq(kinds.count(EnemyTuning.AttackKind.RANGED), 1, "one archer")


func test_high_ledge_drifts_across_the_pit() -> void:
	var ledge: Platform = level.get_node("LedgeHigh")
	assert_ne(ledge.travel, Vector2.ZERO, "the high ledge moves")
	assert_eq(ledge.travel.y, 0.0, "sideways only")


func test_high_ledge_near_end_is_within_a_jump_of_the_low_ledge() -> void:
	var low: Platform = level.get_node("LedgeLow")
	var high: Platform = level.get_node("LedgeHigh")
	var gap := (high.position.x - high.size.x / 2.0) - (low.position.x + low.size.x / 2.0)
	assert_between(gap, 0.0, 80.0)


func test_high_ledge_far_end_overhangs_ground_c() -> void:
	var high: Platform = level.get_node("LedgeHigh")
	var ground_c: Platform = level.get_node("GroundC")
	var far_right_edge := high.position.x + high.travel.x + high.size.x / 2.0
	assert_gt(far_right_edge, ground_c.position.x - ground_c.size.x / 2.0, "the player can drop onto GroundC")


func test_cover_stands_between_the_archer_and_where_the_player_lands() -> void:
	var ground_b: Platform = level.get_node("GroundB")
	var archer: Node2D = level.get_node("ArcherGroundB")
	var ground_top := ground_b.position.y - ground_b.size.y / 2.0
	var cover_on_b := get_tree().get_nodes_in_group("cover").filter(func(c: Node2D) -> bool:
		return c.position.y == ground_top and c.position.x > ground_b.position.x - ground_b.size.x / 2.0 + 60.0 \
			and c.position.x < archer.position.x - 100.0)
	assert_gte(cover_on_b.size(), 2, "a crate and a barrel to hide behind")


func _top(platform: Platform) -> float:
	return platform.position.y - platform.size.y / 2.0


func test_goal_sits_on_a_raised_perch() -> void:
	var perch: Platform = level.get_node("GoalPerch")
	var ground_c: Platform = level.get_node("GroundC")
	assert_lt(_top(perch), _top(ground_c) - 100.0, "well above GroundC")
	assert_between(level.goal.position.x, perch.position.x - perch.size.x / 2.0, perch.position.x + perch.size.x / 2.0)
	assert_lt(level.goal.position.y, _top(perch))


func test_lift_carries_the_player_from_ground_c_up_to_the_perch() -> void:
	var lift: Platform = level.get_node("Lift")
	var perch: Platform = level.get_node("GoalPerch")
	var ground_c: Platform = level.get_node("GroundC")
	assert_eq(lift.travel.x, 0.0, "straight up and down")
	assert_lt(lift.travel.y, 0.0)
	assert_between(_top(ground_c) - _top(lift), 20.0, 80.0, "bottom stop is a short jump up from GroundC")
	assert_almost_eq(_top(lift) + lift.travel.y, _top(perch), 2.0, "top stop is level with the perch")
	var gap := (perch.position.x - perch.size.x / 2.0) - (lift.position.x + lift.size.x / 2.0)
	assert_between(gap, 0.0, 20.0, "a step across to the perch")


func test_lift_clears_the_samurai_below() -> void:
	var lift: Platform = level.get_node("Lift")
	var samurai: Node2D = level.get_node("SamuraiGate")
	assert_lt(lift.position.y + lift.size.y / 2.0, samurai.position.y - 16.0)


func test_breakable_crate_guards_the_gate() -> void:
	var perch: Platform = level.get_node("GoalPerch")
	var lift: Platform = level.get_node("Lift")
	var crate: Node2D = level.get_node("GateCrate")
	assert_true(crate is Breakable)
	assert_eq(crate.position.y, _top(perch), "stands on the perch")
	assert_between(crate.position.x, lift.position.x + lift.size.x / 2.0, level.goal.position.x)
