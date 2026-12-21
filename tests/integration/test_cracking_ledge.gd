# ABOUTME: Integration tests for CrackingLedge: two strikes crack then crumble it, unbreakable ones only shake, it
# ABOUTME: restores, and it is a one-way see-through ledge that drops the real player when it crumbles.
extends GutTest

const LedgeScene := preload("res://scenes/cracking_ledge.tscn")
const PlayerScene := preload("res://scenes/player.tscn")

var player: Player


func after_each() -> void:
	for group in ["damage_numbers", "hit_sparks", "shurikens", "dash_shadows"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()


## A ledge whose top edge is at y=180.
func _ledge(unbreakable: bool = false) -> CrackingLedge:
	var ledge: CrackingLedge = LedgeScene.instantiate()
	ledge.width = 120.0
	ledge.wall_side = 1
	ledge.unbreakable = unbreakable
	ledge.position = Vector2(0, 180 + CrackingLedge.THICKNESS / 2.0)
	add_child_autofree(ledge)
	return ledge


func test_two_strikes_crack_then_crumble() -> void:
	var ledge := _ledge()
	assert_eq(ledge.state(), CrackingLedge.State.SOLID)
	watch_signals(ledge)
	ledge.strike()
	assert_eq(ledge.state(), CrackingLedge.State.CRACKED)
	assert_false(ledge.get_node("CollisionShape2D").disabled)
	ledge.strike()
	assert_eq(ledge.state(), CrackingLedge.State.CRUMBLED)
	assert_signal_emitted(ledge, "crumbled")
	await wait_seconds(CrackingLedge.SHAKE_TIME + 0.2)
	assert_true(ledge.get_node("CollisionShape2D").disabled)
	assert_false(ledge.is_in_group(Player.SEE_THROUGH_GROUP))


func test_an_unbreakable_ledge_never_crumbles() -> void:
	var ledge := _ledge(true)
	for i in 5:
		ledge.strike()
	assert_eq(ledge.state(), CrackingLedge.State.SOLID)
	assert_false(ledge.get_node("CollisionShape2D").disabled)


func test_restore_brings_it_back() -> void:
	var ledge := _ledge()
	ledge.strike()
	ledge.strike()
	await wait_seconds(CrackingLedge.SHAKE_TIME + 0.2)
	ledge.restore()
	await wait_physics_frames(2)
	assert_eq(ledge.state(), CrackingLedge.State.SOLID)
	assert_false(ledge.get_node("CollisionShape2D").disabled)
	assert_true(ledge.is_in_group(Player.SEE_THROUGH_GROUP))
	assert_eq(ledge.modulate.a, 1.0)


func test_a_ledge_is_one_way_and_see_through() -> void:
	var ledge := _ledge()
	assert_true(ledge.get_node("CollisionShape2D").one_way_collision)
	assert_true(ledge.is_in_group(Player.SEE_THROUGH_GROUP))


func test_standing_on_a_crumbling_ledge_drops_him() -> void:
	var ledge := _ledge()
	player = PlayerScene.instantiate()
	player.position = Vector2(0, 164)
	add_child_autofree(player)
	await wait_physics_frames(6)
	assert_true(player.is_on_floor(), "he stands on the ledge")
	var hp := player.health.hp
	ledge.strike()
	ledge.strike()
	await wait_seconds(0.5)
	assert_false(player.is_on_floor())
	assert_eq(player.health.hp, hp)
