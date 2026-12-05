# ABOUTME: Integration tests for the Roof Stalker's thrown hazards with the real player: a falling tile shows its shadow,
# ABOUTME: then strikes only as it lands (a dash slips through); a thrown star flies to its spot and sticks there.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const TileScene := preload("res://scenes/tile_drop.tscn")
const StarScene := preload("res://scenes/thrown_star.tscn")
const FLOOR_Y := 200.0

var player: Player


func before_each() -> void:
	var floor_platform: Platform = PlatformScene.instantiate()
	floor_platform.size = Vector2(4000, 40)
	floor_platform.position = Vector2(0, FLOOR_Y + 20)
	add_child_autofree(floor_platform)
	player = PlayerScene.instantiate()
	player.position = Vector2(0, FLOOR_Y - 16)
	add_child_autofree(player)
	await wait_physics_frames(4)


func after_each() -> void:
	for action in ["move_left", "move_right", "jump", "dash"]:
		Input.action_release(action)
	for group in ["damage_numbers", "hit_sparks", "tile_drops", "thrown_stars", "dash_shadows"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()


func _tile(x: float, warning: float = 0.5) -> TileDrop:
	var tile: TileDrop = TileScene.instantiate()
	tile.position = Vector2(x, FLOOR_Y)
	add_child_autofree(tile)
	tile.drop(warning)
	return tile


func test_a_tile_shows_its_shadow_and_does_no_harm_until_it_lands() -> void:
	var tile := _tile(0.0, 0.5)
	await wait_seconds(0.3)
	assert_true(tile.is_in_group("tile_drops"))
	assert_false(tile.is_striking())
	assert_eq(player.health.hp, player.health.max_hp, "the shadow alone is harmless")
	assert_gt(tile.time_left(), 0.0)


func test_a_landing_tile_costs_a_heart() -> void:
	_tile(0.0, 0.3)
	await wait_seconds(0.5)
	assert_eq(player.health.hp, player.health.max_hp - 1)


func test_a_tile_beside_hopmaru_misses() -> void:
	_tile(90.0, 0.3)
	await wait_seconds(0.5)
	assert_eq(player.health.hp, player.health.max_hp)


func test_a_dash_slips_through_a_landing_tile() -> void:
	var tile := _tile(60.0, 0.3)
	while tile.time_left() > 0.1:
		await wait_physics_frames(1)
	Input.action_press(&"dash")
	await wait_physics_frames(1)
	Input.action_release(&"dash")
	await wait_seconds(0.4)
	assert_eq(player.health.hp, player.health.max_hp)


func test_a_tile_is_gone_soon_after_it_lands() -> void:
	var tile := _tile(300.0, 0.2)
	await wait_seconds(0.8)
	assert_false(is_instance_valid(tile))


func _star(from: Vector2, to: Vector2) -> ThrownStar:
	var star: ThrownStar = StarScene.instantiate()
	add_child_autofree(star)
	star.launch(from, to, 320.0)
	return star


func test_a_star_flies_to_its_spot_on_the_street() -> void:
	var star := _star(Vector2(400, 0), Vector2(500, FLOOR_Y))
	assert_true(star.is_in_group("thrown_stars"))
	await wait_seconds(0.3)
	assert_gt(star.global_position.x, 400.0)
	assert_gt(star.global_position.y, 0.0)
	await wait_seconds(0.8)
	assert_false(is_instance_valid(star), "it sticks in the street and is gone")


func test_a_star_costs_a_heart() -> void:
	_star(Vector2(0, 0), Vector2(0, FLOOR_Y))
	await wait_seconds(0.8)
	assert_eq(player.health.hp, player.health.max_hp - 1)


func test_a_dashing_hopmaru_passes_through_a_star() -> void:
	_star(Vector2(60, FLOOR_Y - 20), Vector2(60, FLOOR_Y))
	Input.action_press(&"dash")
	await wait_physics_frames(1)
	Input.action_release(&"dash")
	await wait_seconds(0.3)
	assert_eq(player.health.hp, player.health.max_hp)


func test_a_star_knows_where_it_lands() -> void:
	var star := _star(Vector2(400, 0), Vector2(500, FLOOR_Y))
	assert_eq(star.landing_spot(), Vector2(500, FLOOR_Y))
