# ABOUTME: Unit tests for PlayerAnimation, which maps movement state to an animation name and facing.
# ABOUTME: Keeps the animation rules testable without a scene.
extends GutTest


func test_idle_when_standing_still_on_floor() -> void:
	assert_eq(PlayerAnimation.pick(Vector2.ZERO, true), &"idle")


func test_run_when_moving_on_floor() -> void:
	assert_eq(PlayerAnimation.pick(Vector2(200, 0), true), &"run")
	assert_eq(PlayerAnimation.pick(Vector2(-200, 0), true), &"run")


func test_tiny_drift_still_counts_as_idle() -> void:
	assert_eq(PlayerAnimation.pick(Vector2(2, 0), true), &"idle")


func test_jump_when_rising_in_air() -> void:
	assert_eq(PlayerAnimation.pick(Vector2(0, -300), false), &"jump")


func test_fall_when_descending_in_air() -> void:
	assert_eq(PlayerAnimation.pick(Vector2(150, 300), false), &"fall")


func test_faces_left_when_pressing_left() -> void:
	assert_true(PlayerAnimation.faces_left(-1.0, false))


func test_faces_right_when_pressing_right() -> void:
	assert_false(PlayerAnimation.faces_left(1.0, true))


func test_keeps_facing_when_no_input() -> void:
	assert_true(PlayerAnimation.faces_left(0.0, true))
	assert_false(PlayerAnimation.faces_left(0.0, false))


func test_attack_pose_overrides_movement_animation() -> void:
	assert_eq(PlayerAnimation.pick(Vector2(200, 0), true, &"slash"), &"slash")
	assert_eq(PlayerAnimation.pick(Vector2(0, -300), false, &"throw"), &"throw")


func test_empty_attack_pose_falls_back_to_movement() -> void:
	assert_eq(PlayerAnimation.pick(Vector2(200, 0), true, &""), &"run")


func test_spin_pose_wins_in_the_air() -> void:
	assert_eq(PlayerAnimation.pick(Vector2(0, -300), false, &"spin"), &"spin")


func test_dashing_shows_the_dash_pose_on_the_ground_and_in_the_air() -> void:
	assert_eq(PlayerAnimation.pick(Vector2(420, 0), true, &"", true), &"dash")
	assert_eq(PlayerAnimation.pick(Vector2(420, 0), false, &"", true), &"dash")


func test_an_attack_pose_beats_the_dash_pose() -> void:
	assert_eq(PlayerAnimation.pick(Vector2(420, 0), true, &"dash_slash", true), &"dash_slash")


func test_wall_slide_while_sliding_down_a_wall() -> void:
	assert_eq(PlayerAnimation.pick(Vector2(0, 140), false, &"", false, true), &"wall_slide")


func test_attacks_and_dashes_win_over_a_wall_slide() -> void:
	assert_eq(PlayerAnimation.pick(Vector2(0, 140), false, &"spin", false, true), &"spin")
	assert_eq(PlayerAnimation.pick(Vector2(0, 140), false, &"", true, true), &"dash")
