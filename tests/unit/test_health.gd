# ABOUTME: Unit tests for Health: damage, invulnerability frames, death and reset.
# ABOUTME: Health is shared by the player (with i-frames) and enemies (without).
extends GutTest

const DT := 1.0 / 60.0


func test_starts_full() -> void:
	var health := Health.new(5, 1.0)
	assert_eq(health.hp, 5)
	assert_eq(health.max_hp, 5)
	assert_false(health.is_dead())


func test_damage_reduces_hp() -> void:
	var health := Health.new(5, 1.0)
	assert_true(health.apply_damage(2))
	assert_eq(health.hp, 3)


func test_invulnerable_right_after_a_hit() -> void:
	var health := Health.new(5, 1.0)
	health.apply_damage(1)
	assert_true(health.is_invulnerable())
	assert_false(health.apply_damage(1), "second hit during i-frames is ignored")
	assert_eq(health.hp, 4)


func test_invulnerability_wears_off() -> void:
	var health := Health.new(5, 0.5)
	health.apply_damage(1)
	for i in int(ceil(0.5 / DT)) + 1:
		health.tick(DT)
	assert_false(health.is_invulnerable())
	assert_true(health.apply_damage(1))
	assert_eq(health.hp, 3)


func test_no_invulnerability_when_time_is_zero() -> void:
	var health := Health.new(4)
	health.apply_damage(1)
	assert_true(health.apply_damage(1))
	assert_eq(health.hp, 2)


func test_hp_never_goes_below_zero() -> void:
	var health := Health.new(3)
	health.apply_damage(10)
	assert_eq(health.hp, 0)
	assert_true(health.is_dead())


func test_dead_ignores_damage() -> void:
	var health := Health.new(1)
	health.apply_damage(1)
	assert_false(health.apply_damage(1))


func test_reset_restores_full_health_and_clears_invulnerability() -> void:
	var health := Health.new(5, 1.0)
	health.apply_damage(5)
	health.reset()
	assert_eq(health.hp, 5)
	assert_false(health.is_dead())
	assert_false(health.is_invulnerable())


func test_raising_the_max_adds_hearts_and_fills_them() -> void:
	var health := Health.new(5, 1.0)
	health.apply_damage(2)
	health.raise_max(1)
	assert_eq(health.max_hp, 6)
	assert_eq(health.hp, 4, "the new heart comes full; the lost ones stay lost")
	health.reset()
	assert_eq(health.hp, 6, "a reset fills the raised max")


func test_lose_takes_hp_even_while_invulnerable() -> void:
	var health := Health.new(5, 1.0)
	health.apply_damage(1)
	assert_true(health.is_invulnerable())
	health.lose(1)
	assert_eq(health.hp, 3)
	assert_true(health.is_invulnerable(), "and grants a fresh invulnerability window")


func test_lose_never_goes_below_zero() -> void:
	var health := Health.new(2)
	health.lose(5)
	assert_eq(health.hp, 0)
	assert_true(health.is_dead())
