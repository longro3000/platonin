# ABOUTME: Integration tests for the ninja village scenery in the main level.
# ABOUTME: Covers sky, parallax depth ordering, platform styles, and decorations that never block the player.
extends GutTest

const MainScene := preload("res://scenes/main.tscn")

var level: Level


func before_each() -> void:
	level = MainScene.instantiate()
	add_child_autofree(level)


func test_sky_sits_behind_the_world() -> void:
	var sky_layer: CanvasLayer = level.get_node("SkyLayer")
	assert_lt(sky_layer.layer, 0)
	assert_true(sky_layer.get_node("Sky") is TextureRect)


func test_far_layers_scroll_slower_than_near_layers() -> void:
	var mountains: Parallax2D = level.get_node("Mountains")
	var village: Parallax2D = level.get_node("Village")
	assert_lt(mountains.scroll_scale.x, village.scroll_scale.x)
	assert_lt(village.scroll_scale.x, 1.0)


func test_parallax_layers_repeat_so_they_never_run_out() -> void:
	for layer_name in ["Mountains", "Village"]:
		var layer: Parallax2D = level.get_node(layer_name)
		assert_gt(layer.repeat_size.x, 0.0, "%s should repeat horizontally" % layer_name)


func test_parallax_copies_cover_the_screen_on_both_sides() -> void:
	# repeat_times copies are spread evenly to both sides of the original.
	var screen_width: float = ProjectSettings.get_setting("display/window/size/viewport_width")
	for layer_name in ["Mountains", "Village"]:
		var layer: Parallax2D = level.get_node(layer_name)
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
		assert_eq(node.find_children("*", "CollisionObject2D").size(), 0)


func test_camera_is_zoomed_in_by_half() -> void:
	var camera: Camera2D = level.get_node("Player/Camera2D")
	assert_eq(camera.zoom, Vector2(1.5, 1.5))


func test_level_has_training_dummies_on_the_route() -> void:
	var dummies := level.get_tree().get_nodes_in_group("dummies")
	assert_gte(dummies.size(), 2)


func test_level_has_a_samurai_and_an_archer() -> void:
	var kinds := []
	for enemy in level.get_tree().get_nodes_in_group("enemies"):
		kinds.append(enemy.tuning.attack_kind)
	assert_eq(kinds.count(EnemyTuning.AttackKind.MELEE), 1, "one samurai")
	assert_eq(kinds.count(EnemyTuning.AttackKind.RANGED), 1, "one archer")
