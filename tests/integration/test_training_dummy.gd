# ABOUTME: Integration tests for the straw training dummy: taking damage, breaking, and ignoring hits once broken.
# ABOUTME: The dummy is the first thing in the game the katana and shuriken can hit.
extends GutTest

const DummyScene := preload("res://scenes/training_dummy.tscn")

var dummy: TrainingDummy


func before_each() -> void:
	dummy = DummyScene.instantiate()
	add_child_autofree(dummy)
	watch_signals(dummy)


func after_each() -> void:
	_free_leftover_effects()


## Effects and projectiles parent themselves to the test node; free any still alive.
func _free_leftover_effects() -> void:
	for group in ["damage_numbers", "hit_sparks", "arrows", "shurikens"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()


func test_starts_at_full_health() -> void:
	assert_eq(dummy.hp, dummy.max_hp)
	assert_false(dummy.is_destroyed())


func test_hit_reduces_health_and_emits_hit() -> void:
	dummy.take_hit(1)
	assert_eq(dummy.hp, dummy.max_hp - 1)
	assert_signal_emitted_with_parameters(dummy, "hit", [1])
	assert_eq(dummy.hits_taken, 1)


func test_hit_shows_hit_frame() -> void:
	dummy.take_hit(1)
	assert_eq(dummy.get_node("Sprite").animation, &"hit")


func test_returns_to_idle_after_hit_flash() -> void:
	dummy.take_hit(1)
	await wait_seconds(0.5)
	assert_eq(dummy.get_node("Sprite").animation, &"idle")


func test_breaks_when_health_runs_out() -> void:
	dummy.take_hit(dummy.max_hp)
	assert_true(dummy.is_destroyed())
	assert_signal_emitted(dummy, "destroyed")
	assert_eq(dummy.get_node("Sprite").animation, &"broken")


func test_broken_dummy_stays_broken_after_flash_time() -> void:
	dummy.take_hit(dummy.max_hp)
	await wait_seconds(0.5)
	assert_eq(dummy.get_node("Sprite").animation, &"broken")


func test_broken_dummy_ignores_further_hits() -> void:
	dummy.take_hit(dummy.max_hp)
	dummy.take_hit(1)
	assert_eq(dummy.hits_taken, 1)
	assert_signal_emit_count(dummy, "destroyed", 1)


func test_broken_dummy_stops_being_a_target() -> void:
	dummy.take_hit(dummy.max_hp)
	await wait_physics_frames(2)
	assert_false(dummy.monitorable)


func test_is_on_the_hittable_layer_and_never_blocks_movement() -> void:
	assert_true(dummy is Area2D, "an Area2D cannot block the player")
	assert_eq(dummy.collision_layer, Combat.HITTABLE_LAYER)
