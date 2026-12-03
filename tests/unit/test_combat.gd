# ABOUTME: Unit tests for the shared Combat helpers, such as which way a touch pushes the player.
# ABOUTME: Pure functions only; no scenes.
extends GutTest


func test_pushes_away_to_the_right_when_target_is_right_of_source() -> void:
	assert_eq(Combat.away_from(100.0, 130.0, -1.0), 1.0)


func test_pushes_away_to_the_left_when_target_is_left_of_source() -> void:
	assert_eq(Combat.away_from(100.0, 70.0, 1.0), -1.0)


func test_uses_fallback_when_exactly_on_top() -> void:
	assert_eq(Combat.away_from(100.0, 100.0, -1.0), -1.0)
	assert_eq(Combat.away_from(100.0, 100.0, 1.0), 1.0)
