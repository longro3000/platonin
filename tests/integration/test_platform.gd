# ABOUTME: Integration tests for Platform: collision sizing, one-way ledges and the tiled pixel-art style it draws.
# ABOUTME: Each style must use its own top and fill tiles and repeat them across the platform.
extends GutTest

const PlatformScene := preload("res://scenes/platform.tscn")


func _make(style: Platform.Style, size: Vector2) -> Platform:
	var platform: Platform = PlatformScene.instantiate()
	platform.style = style
	platform.size = size
	add_child_autofree(platform)
	return platform


func test_collision_matches_size() -> void:
	var platform := _make(Platform.Style.GROUND, Vector2(300, 80))
	var shape: RectangleShape2D = platform.get_node("CollisionShape2D").shape
	assert_eq(shape.size, Vector2(300, 80))


func test_resizing_updates_collision() -> void:
	var platform := _make(Platform.Style.GROUND, Vector2(300, 80))
	platform.size = Vector2(120, 32)
	var shape: RectangleShape2D = platform.get_node("CollisionShape2D").shape
	assert_eq(shape.size, Vector2(120, 32))


func test_ground_style_uses_grass_and_dirt_tiles() -> void:
	var tiles := _make(Platform.Style.GROUND, Vector2(64, 64)).tile_textures()
	assert_eq(tiles[0].resource_path, "res://assets/tiles/ground_top.png")
	assert_eq(tiles[1].resource_path, "res://assets/tiles/ground_fill.png")


func test_wood_style_uses_plank_tiles() -> void:
	var tiles := _make(Platform.Style.WOOD, Vector2(64, 32)).tile_textures()
	assert_eq(tiles[0].resource_path, "res://assets/tiles/wood_top.png")
	assert_eq(tiles[1].resource_path, "res://assets/tiles/wood_fill.png")


func test_stone_style_uses_brick_tile_throughout() -> void:
	var tiles := _make(Platform.Style.STONE, Vector2(64, 64)).tile_textures()
	assert_eq(tiles[0].resource_path, "res://assets/tiles/stone.png")
	assert_eq(tiles[1].resource_path, "res://assets/tiles/stone.png")


func test_moss_style_uses_the_forest_floor_tiles() -> void:
	var tiles := _make(Platform.Style.MOSS, Vector2(64, 64)).tile_textures()
	assert_eq(tiles[0].resource_path, "res://assets/tiles/moss_top.png")
	assert_eq(tiles[1].resource_path, "res://assets/tiles/moss_fill.png")


func test_bamboo_style_uses_lashed_pole_tiles() -> void:
	var tiles := _make(Platform.Style.BAMBOO, Vector2(64, 32)).tile_textures()
	assert_eq(tiles[0].resource_path, "res://assets/tiles/bamboo_top.png")
	assert_eq(tiles[1].resource_path, "res://assets/tiles/bamboo_fill.png")


func test_cave_style_uses_root_cave_tiles() -> void:
	var tiles := _make(Platform.Style.CAVE, Vector2(64, 64)).tile_textures()
	assert_eq(tiles[0].resource_path, "res://assets/tiles/cave_top.png")
	assert_eq(tiles[1].resource_path, "res://assets/tiles/cave_fill.png")


func test_hall_style_uses_the_temple_hall_tiles() -> void:
	var tiles := _make(Platform.Style.HALL, Vector2(64, 64)).tile_textures()
	assert_eq(tiles[0].resource_path, "res://assets/tiles/hall_top.png")
	assert_eq(tiles[1].resource_path, "res://assets/tiles/hall_fill.png")


func test_tiles_repeat_across_platform() -> void:
	var platform := _make(Platform.Style.WOOD, Vector2(140, 32))
	assert_eq(platform.texture_repeat, CanvasItem.TEXTURE_REPEAT_ENABLED)


## A 16x16 body standing at position, to probe which ways a platform stops it.
func _probe_at(position: Vector2) -> CharacterBody2D:
	var body := CharacterBody2D.new()
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(16, 16)
	shape.shape = box
	body.add_child(shape)
	add_child_autofree(body)
	body.global_position = position
	return body


func test_a_platform_blocks_from_below_unless_one_way() -> void:
	var platform := _make(Platform.Style.PRISON, Vector2(128, 16))
	assert_false(platform.one_way, "platforms are solid all round unless told otherwise")
	var body := _probe_at(Vector2(0, 40))
	await wait_physics_frames(1)
	assert_true(body.test_move(body.global_transform, Vector2(0, -80)), "a solid platform stops a rise from below")


func test_a_one_way_platform_is_jumped_up_through_and_stood_on() -> void:
	var platform := _make(Platform.Style.PRISON, Vector2(128, 16))
	platform.one_way = true
	# Side by side, so the rising probe never meets the other.
	var below := _probe_at(Vector2(-40, 40))
	var above := _probe_at(Vector2(40, -40))
	await wait_physics_frames(1)
	assert_false(below.test_move(below.global_transform, Vector2(0, -80)), "a rise from below passes up through it")
	assert_true(above.test_move(above.global_transform, Vector2(0, 80)), "a fall from above lands on it")
	platform.size = Vector2(64, 16)
	await wait_physics_frames(1)
	assert_false(below.test_move(below.global_transform, Vector2(0, -80)), "it stays one-way when resized")
