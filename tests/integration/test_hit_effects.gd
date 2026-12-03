# ABOUTME: Integration tests for shared hit effects: floating damage numbers and hit sparks.
# ABOUTME: Both must clean themselves up so long fights don't leak nodes.
extends GutTest


func test_damage_number_rises_and_disappears() -> void:
	HitEffects.damage_number(self, Vector2(100, 100), 3, Color.WHITE)
	var numbers := get_tree().get_nodes_in_group("damage_numbers")
	assert_eq(numbers.size(), 1)
	var label: Label = numbers[0]
	assert_eq(label.text, "3")
	var start_y := label.position.y
	await wait_seconds(0.3)
	assert_lt(label.position.y, start_y, "number floats upward")
	await wait_seconds(0.8)
	assert_false(is_instance_valid(label))


func test_sparks_burst_and_clean_up() -> void:
	HitEffects.sparks(self, Vector2(100, 100), 1.0, Color.WHITE)
	var sparks := get_tree().get_nodes_in_group("hit_sparks")
	assert_eq(sparks.size(), 1)
	assert_true((sparks[0] as CPUParticles2D).emitting)
	await wait_seconds(1.0)
	assert_eq(get_tree().get_nodes_in_group("hit_sparks").size(), 0)
