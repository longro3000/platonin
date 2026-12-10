# ABOUTME: Integration tests for the breakable wall: solid until two katana hits or one Dive Strike break it, shuriken
# ABOUTME: only clink, each hit deepens its cracks, and once broken it lets Hopmaru and enemy sight through.
extends GutTest

const WallScene := preload("res://scenes/breakable_wall.tscn")
const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const STAND_Y := 164.0


func after_each() -> void:
	for action in ["move_left", "move_right", "slash"]:
		Input.action_release(action)
	for group in ["damage_numbers", "hit_sparks"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()


func _wall(position := Vector2.ZERO, size := Vector2(160, 64)) -> BreakableWall:
	var wall: BreakableWall = WallScene.instantiate()
	wall.size = size
	wall.position = position
	add_child_autofree(wall)
	watch_signals(wall)
	return wall


## A box body a little left of the wall, which tries to move right through it.
func _box(wall: BreakableWall) -> CharacterBody2D:
	var body := CharacterBody2D.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(20, 20)
	shape.shape = rect
	body.add_child(shape)
	body.position = wall.position - Vector2(wall.size.x / 2.0 + 30.0, 0.0)
	add_child_autofree(body)
	return body


func _tap(action: StringName) -> void:
	var down := InputEventAction.new()
	down.action = action
	down.pressed = true
	Input.parse_input_event(down)
	Input.flush_buffered_events()
	await wait_physics_frames(2)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()


func test_it_is_solid_until_broken() -> void:
	var wall := _wall(Vector2(300, 100))
	var body := _box(wall)
	await wait_physics_frames(2)
	var start := body.position
	assert_not_null(body.move_and_collide(Vector2(200, 0), true), "the intact wall blocks the way")
	wall.take_strike(1, 1.0, &"slash")
	wall.take_strike(1, 1.0, &"slash")
	await wait_physics_frames(2)
	assert_null(body.move_and_collide(Vector2(200, 0), true), "the broken wall lets it through")
	assert_eq(body.position, start, "test moves were only probes")


func test_two_katana_hits_break_it() -> void:
	var wall := _wall()
	assert_eq(wall.hits_left(), BreakableWall.HITS_TO_BREAK)
	wall.take_strike(1, 1.0, &"slash")
	assert_eq(wall.hits_left(), 1)
	assert_false(wall.is_broken())
	assert_signal_not_emitted(wall, "broken")
	wall.take_strike(1, 1.0, &"slash")
	assert_true(wall.is_broken())
	assert_signal_emit_count(wall, "broken", 1)


func test_a_broken_wall_breaks_only_once() -> void:
	var wall := _wall()
	for i in 4:
		wall.take_strike(1, 1.0, &"slash")
	wall.take_strike(2, 0.0, &"dive_strike")
	assert_signal_emit_count(wall, "broken", 1)
	assert_eq(wall.hits_left(), 0)


func test_each_melee_kind_counts_as_one_hit() -> void:
	for kind in [&"spin", &"dash_slash", &"spear_charge"]:
		var wall := _wall()
		wall.take_strike(3, 1.0, kind)
		assert_eq(wall.hits_left(), 1, kind)
		assert_false(wall.is_broken(), kind)


func test_a_dive_strike_breaks_it_at_once() -> void:
	var wall := _wall()
	wall.take_strike(2, 0.0, &"dive_strike")
	assert_true(wall.is_broken())
	assert_signal_emit_count(wall, "broken", 1)


func test_shuriken_never_break_it() -> void:
	var wall := _wall()
	for i in 5:
		wall.take_hit(1, 1.0)
	assert_eq(wall.hits_left(), 2)
	assert_false(wall.is_broken())
	assert_gt(get_tree().get_nodes_in_group("hit_sparks").size(), 0, "a shuriken clinks off it")


func test_a_hook_strike_is_not_a_blade() -> void:
	var wall := _wall()
	wall.take_strike(1, 1.0, &"hook")
	assert_eq(wall.hits_left(), 2)


func test_melee_hits_reach_it_through_its_hurtbox() -> void:
	var wall := _wall()
	var hurtbox: Area2D = wall.get_node("Hurtbox")
	assert_true(hurtbox is StrikeHurtbox)
	assert_eq(hurtbox.collision_layer, 4, "on the layer Hopmaru's katana and shuriken hit, as crates are")
	Combat.melee_hit(hurtbox, 1, 1.0, &"slash")
	assert_eq(wall.hits_left(), 1)


func test_hopmaru_slashes_it_open() -> void:
	var floor_platform: Platform = PlatformScene.instantiate()
	floor_platform.size = Vector2(2000, 40)
	floor_platform.position = Vector2(0, 200)
	add_child_autofree(floor_platform)
	var player: Player = PlayerScene.instantiate()
	player.position = Vector2(0, STAND_Y)
	add_child_autofree(player)
	var wall := _wall(Vector2(104, 148))  # its left face 24px ahead of him, where a crate gets slashed
	await wait_physics_frames(10)
	await _tap(&"slash")
	await wait_seconds(0.4)
	assert_eq(wall.hits_left(), 1, "the first slash lands")
	await _tap(&"slash")
	await wait_physics_frames(3)
	assert_true(wall.is_broken())


func test_the_first_hit_shows() -> void:
	var wall := _wall()
	var before := wall.crack_lines().size()
	assert_gt(before, 0, "an intact wall is already cracked")
	wall.take_strike(1, 1.0, &"slash")
	assert_gt(wall.crack_lines().size(), before, "the first hit adds cracks")
	assert_gt(get_tree().get_nodes_in_group("hit_sparks").size(), 0, "dust puffs off it")


func test_the_first_hit_keeps_the_cracks_it_had() -> void:
	var wall := _wall()
	var before := wall.crack_lines()
	wall.take_strike(1, 1.0, &"slash")
	assert_eq(wall.crack_lines().slice(0, before.size()), before)


func test_it_stops_blocking_sight_once_broken() -> void:
	var wall := _wall()
	assert_true(wall.is_in_group("cover"))
	assert_true(wall.is_in_group("breakable_walls"))
	wall.take_strike(2, 0.0, &"dive_strike")
	assert_false(wall.is_in_group("cover"))
	assert_false(wall.is_in_group("breakable_walls"))


func test_once_broken_only_the_dark_passage_shows() -> void:
	var wall := _wall()
	wall.take_strike(2, 0.0, &"dive_strike")
	assert_false(wall.get_node("Face").visible)
	assert_false(wall.get_node("Rubble").visible)
	assert_true(wall.get_node("Inside").visible)
	await wait_physics_frames(2)
	assert_false(wall.get_node("Hurtbox").monitorable, "no more hits land on it")


func test_its_cracks_never_flicker() -> void:
	var a := _wall(Vector2.ZERO, Vector2(180, 120))
	var b := _wall(Vector2(400, 0), Vector2(180, 120))
	assert_eq(a.crack_lines(), b.crack_lines())
	a.take_strike(1, 1.0, &"slash")
	b.take_strike(1, -1.0, &"spin")
	assert_eq(a.crack_lines(), b.crack_lines(), "the same after the same number of hits")


func test_its_cracks_stay_on_its_face() -> void:
	var wall := _wall(Vector2.ZERO, Vector2(120, 108))
	wall.take_strike(1, 1.0, &"slash")
	var face := Rect2(-wall.size / 2.0, wall.size).grow(0.01)
	for line in wall.crack_lines():
		for point in line:
			assert_true(face.has_point(point), "%s inside %s" % [point, face])


func test_a_floor_block_sits_its_rubble_on_top() -> void:
	var wall := _wall()
	var rubble: Sprite2D = wall.get_node("Rubble")
	var half_height := rubble.get_rect().size.y * rubble.scale.y / 2.0
	assert_almost_eq(rubble.position.y + half_height, wall.size.y / 2.0, 0.01, "a wall's rubble sits at its foot")
	wall.floor_block = true
	assert_lt(rubble.position.y, -wall.size.y / 2.0, "a floor block's rubble sits above its top edge")
	assert_almost_eq(rubble.position.y + half_height, -wall.size.y / 2.0, 0.01, "resting on it")


func test_its_parts_match_its_size() -> void:
	var wall := _wall(Vector2.ZERO, Vector2(120, 108))
	var body_shape: RectangleShape2D = wall.get_node("CollisionShape2D").shape
	var hurt_shape: RectangleShape2D = wall.get_node("Hurtbox/CollisionShape2D").shape
	var inside: ColorRect = wall.get_node("Inside")
	assert_eq(body_shape.size, Vector2(120, 108))
	assert_eq(hurt_shape.size, Vector2(120, 108))
	assert_eq(inside.position, Vector2(-60, -54))
	assert_eq(inside.size, Vector2(120, 108))


func test_it_hides_a_shortcut_unless_told_otherwise() -> void:
	var wall := _wall()
	assert_eq(wall.hides, &"shortcut")
	assert_eq(BreakableWall.HIDDEN_THINGS, [&"gate", &"secret", &"shortcut"] as Array[StringName])
