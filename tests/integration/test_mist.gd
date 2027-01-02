# ABOUTME: Integration tests for the mist on the mist maze fixture: Hopmaru and lit lanterns clear circles in it (a lantern
# ABOUTME: lit mid-run too), a foe it hides shows only its eyes (none while not shown), one in a clear circle shows whole,
# ABOUTME: and it draws under the HUD.
extends GutTest

const MistMazeScene := preload("res://tests/fixtures/mist_maze.tscn")
## A spot in the middle of the mist, past every light, on the hall's floor.
const DEEP_IN_THE_MIST := Vector2(1000, 240)
## How close a drawn pair of eyes must be to where a foe's eyes sit.
const EYE_TOLERANCE := 0.01

var level: Level
var mist: Mist


func before_each() -> void:
	Progress.clear()
	level = null


func after_each() -> void:
	if is_instance_valid(level):
		level.free()
	for group in ["damage_numbers", "hit_sparks", "shurikens", "dash_shadows"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()
	Progress.clear()


## Opens the mist maze with its foes held still, so where they stand and face is fixed while a test reads it.
func _open() -> void:
	level = MistMazeScene.instantiate()
	for child in level.get_children():
		if child is Enemy:
			child.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(level)
	mist = level.get_node("Mist")
	await wait_process_frames(2)


func _has_hole(at: Vector2, radius: float) -> bool:
	return mist.holes().any(func(hole: Vector3) -> bool:
		return Vector2(hole.x, hole.y).distance_to(at) < 0.01 and is_equal_approx(hole.z, radius))


func _eyes_at(spot: Vector2) -> bool:
	return mist.eyes().any(func(eye: Vector2) -> bool: return eye.distance_to(spot) < EYE_TOLERANCE)


## Whether any pair of eyes is drawn on the foe's body.
func _eyes_on(foe: Enemy) -> bool:
	var body := _body_of(foe)
	return mist.eyes().any(func(eye: Vector2) -> bool: return body.has_point(eye))


func _body_of(foe: Enemy) -> Rect2:
	var shape_node := foe.get_node("CollisionShape2D") as CollisionShape2D
	var rect := shape_node.shape.get_rect()
	return Rect2(foe.global_position + shape_node.position + rect.position, rect.size)


func test_hopmaru_always_stands_in_a_clear_circle() -> void:
	await _open()
	assert_true(_has_hole(level.player.global_position, MistRules.PLAYER_CLEAR), "a 96px circle around him at the start")
	level.player.global_position = DEEP_IN_THE_MIST
	await wait_process_frames(1)
	var at := level.player.global_position
	assert_true(MistRules.in_mist(at, mist.rects), "he stands in the mist")
	assert_true(_has_hole(at, MistRules.PLAYER_CLEAR), "his circle follows him")
	assert_false(mist.hides(at), "the mist never hides him")
	assert_false(mist.hides(at + Vector2(80, 0)), "nor what stands right beside him")
	assert_true(mist.hides(at + Vector2(120, 0)), "but it hides what stands past his circle")
	for wisp in [Mist.WISP_MIN, Mist.WISP_MAX]:
		var edge: float = Mist.FEATHER * wisp
		assert_eq(mist.cover(at + Vector2(80, 0), edge), 0.0, "no mist at all is drawn 80px beside him")
		assert_eq(mist.cover(at + Vector2(MistRules.PLAYER_CLEAR - 1.0, 0), edge), 0.0, "nor out to his circle's edge")
		assert_almost_eq(mist.cover(at + Vector2(MistRules.PLAYER_CLEAR + edge, 0), edge), 1.0, 0.001,
			"whole mist a feather past it")


func test_a_lit_lantern_clears_its_circle() -> void:
	await _open()
	var lantern := level.get_node("Lantern1") as StoneLantern
	assert_true(_has_hole(lantern.global_position, MistRules.LANTERN_CLEAR), "a 256px circle around the lit lantern")
	var beside := lantern.global_position + Vector2(200, -16)
	assert_true(MistRules.in_mist(beside, mist.rects), "the spot beside it lies in the mist's rect")
	assert_false(mist.hides(beside), "but in the lantern's circle")
	assert_true(mist.hides(lantern.global_position + Vector2(300, -16)), "the mist closes past its circle")
	for wisp in [Mist.WISP_MIN, Mist.WISP_MAX]:
		var edge: float = Mist.FEATHER * wisp
		var inside := lantern.global_position + Vector2(MistRules.LANTERN_CLEAR - 1.0, 0)
		assert_eq(mist.cover(inside, edge), 0.0, "no mist at all is drawn out to the lantern circle's edge")


func test_lighting_a_lantern_opens_a_hole_there() -> void:
	await _open()
	var lantern := level.get_node("Lantern2") as StoneLantern
	var monk := level.get_node("Monk2") as Enemy
	assert_false(_has_hole(lantern.global_position, MistRules.LANTERN_CLEAR), "an unlit lantern clears nothing")
	assert_true(mist.hides(monk.global_position), "the monk beside it is hidden")
	lantern.light()
	await wait_process_frames(1)
	assert_true(_has_hole(lantern.global_position, MistRules.LANTERN_CLEAR), "lit, it clears its circle in the same run")
	assert_false(mist.hides(monk.global_position), "and the monk in it shows")
	assert_false(_eyes_on(monk), "whole, with no eyes drawn on him")


func test_a_foe_in_the_mist_shows_only_its_eyes() -> void:
	await _open()
	var monk := level.get_node("Monk1") as Enemy
	assert_true(mist.hides(monk.global_position), "the monk past every light is hidden")
	assert_eq(Mist.MIST_COLOR.a, 1.0, "the mist over its rects is opaque, so nothing of him shows through")
	var spot := MistRules.eye_spot(monk.head(), monk.facing())
	assert_true(_eyes_at(spot), "a pair of eyes is drawn at his head, facing his way")
	assert_true(_body_of(monk).has_point(spot), "the eyes sit on his body")
	assert_lt(spot.y, _body_of(monk).get_center().y, "in its upper half")
	var eyes := mist.get_node("Eyes") as CanvasItem
	assert_eq(eyes.get_parent(), mist, "the eyes draw after the mist, as its child")
	assert_eq(_drawn_z(eyes), _drawn_z(mist), "and at its z, so on top of it")
	assert_false(eyes.use_parent_material, "in their own colour, not through the mist's shader")


func test_a_foe_not_shown_gets_no_eyes() -> void:
	await _open()
	var monk := level.get_node("Monk1") as Enemy
	assert_true(_eyes_on(monk), "the monk in the mist shows his eyes")
	monk.hide()
	await wait_process_frames(1)
	assert_true(mist.hides(monk.global_position), "the mist still covers his spot")
	assert_false(_eyes_on(monk), "but a foe not shown (one hiding in the mist) shows no eyes either")
	monk.show()
	await wait_process_frames(1)
	assert_true(_eyes_on(monk), "shown again, his eyes are back")


func test_a_foe_in_a_clear_circle_shows_whole() -> void:
	await _open()
	var samurai := level.get_node("Samurai1") as Enemy
	assert_false(mist.hides(samurai.global_position), "the samurai stands in the lit lantern's circle")
	assert_false(_eyes_on(samurai), "so no eyes are drawn on him")
	assert_eq(mist.eyes().size(), 2, "only the two hidden monks get eyes")


## The z a CanvasItem draws at, counting its parents' when it is relative.
func _drawn_z(item: CanvasItem) -> int:
	var z := 0
	var node: Node = item
	while node is CanvasItem:
		z += (node as CanvasItem).z_index
		if not (node as CanvasItem).z_as_relative:
			break
		node = node.get_parent()
	return z


func test_the_mist_draws_under_the_hud() -> void:
	await _open()
	assert_not_null(level.get_node_or_null("Darkness"), "the fixture is a dark level")
	var hud := level.get_node("HUD") as CanvasLayer
	assert_gt(hud.layer, 0, "the HUD draws on a canvas layer above the level's")
	assert_null(mist.get_canvas_layer_node(), "the mist draws on the level's own canvas, under the HUD")
	var under: Array[String] = []
	var items: Array[Node] = level.find_children("*", "CanvasItem", true, false)
	for item: CanvasItem in items:
		if item == mist or mist.is_ancestor_of(item) or hud.is_ancestor_of(item):
			continue
		if _drawn_z(item) >= _drawn_z(mist):
			under.append(str(level.get_path_to(item)))
	assert_eq(under, [] as Array[String], "the mist draws above every sprite, tile and foe of the level")
