# ABOUTME: Integration tests for Kasumi's cage on its own: breaking its chain drops it onto whatever floor lies below,
# ABOUTME: then its door opens; with no floor under it, it says so loudly and opens where it hangs.
extends GutTest

const CageScene := preload("res://scenes/kasumi_cage.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const HANG_Y := 200.0
const FLOOR_Y := 520.0

var cage: KasumiCage


func before_each() -> void:
	cage = CageScene.instantiate()
	cage.position = Vector2(0.0, HANG_Y)
	add_child_autofree(cage)


func after_each() -> void:
	# Landing kicks up dust sparks beside the cage.
	for node in get_tree().get_nodes_in_group("hit_sparks"):
		node.free()


func _add_floor(top: float) -> void:
	var ground: Platform = PlatformScene.instantiate()
	ground.size = Vector2(400, 40)
	ground.position = Vector2(0.0, top + 20.0)
	add_child_autofree(ground)


func _wait_open(seconds: float) -> bool:
	for i in int(seconds * 60.0):
		if cage.is_open():
			return true
		await wait_physics_frames(1)
	return cage.is_open()


func test_breaking_the_chain_drops_it_onto_the_floor_below() -> void:
	_add_floor(FLOOR_Y)
	await wait_physics_frames(2)
	cage.drop_and_open()
	assert_true(await _wait_open(3.0), "its door opens once it lands")
	assert_almost_eq(cage.global_position.y + KasumiCage.HALF_HEIGHT, FLOOR_Y, 0.5, "its bottom rests on the floor")


func test_with_no_floor_below_it_says_so_and_opens_where_it_hangs() -> void:
	await wait_physics_frames(2)
	cage.drop_and_open()
	assert_push_error("no floor under Kasumi's cage")
	assert_true(await _wait_open(3.0), "its door still opens")
	assert_almost_eq(cage.global_position.y, HANG_Y, 0.5, "it stays where it hung")
