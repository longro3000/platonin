# ABOUTME: Integration tests for the HUD HealthBar: one heart per max HP, full vs empty textures,
# ABOUTME: and updating in place so health changes leave no orphaned heart nodes behind.
extends GutTest

var bar: HealthBar


func before_each() -> void:
	bar = HealthBar.new()
	add_child_autofree(bar)


func test_shows_one_heart_per_max_hp() -> void:
	bar.show_health(3, 5)
	assert_eq(bar.get_child_count(), 5)
	assert_eq(bar.full_hearts(), 3)


func test_losing_health_empties_hearts() -> void:
	bar.show_health(5, 5)
	bar.show_health(2, 5)
	assert_eq(bar.get_child_count(), 5)
	assert_eq(bar.full_hearts(), 2)


func test_health_changes_leave_no_orphans() -> void:
	bar.show_health(5, 5)
	bar.show_health(4, 5)
	bar.show_health(5, 5)
	assert_no_new_orphans()


func test_growing_max_hp_adds_hearts() -> void:
	bar.show_health(3, 3)
	bar.show_health(6, 6)
	assert_eq(bar.get_child_count(), 6)
	assert_eq(bar.full_hearts(), 6)


func test_shrinking_max_hp_removes_hearts() -> void:
	bar.show_health(6, 6)
	bar.show_health(2, 3)
	assert_eq(bar.get_child_count(), 3)
	assert_eq(bar.full_hearts(), 2)
