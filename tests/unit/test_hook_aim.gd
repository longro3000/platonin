# ABOUTME: Unit tests for HookAim, which picks what the Hook catches: the nearest ring or foe within reach along the
# ABOUTME: way Hopmaru aims (facing, or up), inside a cone either side of it.
extends GutTest

const FROM := Vector2(100, 500)
const REACH := 260.0
const CONE := 50.0


func _pick(aim: Vector2, targets: Array[Vector2]) -> int:
	return HookAim.pick(FROM, aim, targets, REACH, CONE)


func test_picks_the_nearest_target_ahead() -> void:
	assert_eq(_pick(Vector2.RIGHT, [FROM + Vector2(200, 0), FROM + Vector2(120, -20)] as Array[Vector2]), 1)


func test_ignores_targets_behind() -> void:
	assert_eq(_pick(Vector2.RIGHT, [FROM + Vector2(-80, 0)] as Array[Vector2]), -1)


func test_ignores_targets_out_of_reach() -> void:
	assert_eq(_pick(Vector2.RIGHT, [FROM + Vector2(REACH + 1.0, 0)] as Array[Vector2]), -1)


func test_ignores_targets_outside_the_cone() -> void:
	var steep := Vector2.RIGHT.rotated(deg_to_rad(-(CONE + 5.0))) * 150.0
	assert_eq(_pick(Vector2.RIGHT, [FROM + steep] as Array[Vector2]), -1)
	var inside := Vector2.RIGHT.rotated(deg_to_rad(-(CONE - 5.0))) * 150.0
	assert_eq(_pick(Vector2.RIGHT, [FROM + inside] as Array[Vector2]), 0)


func test_aiming_up_catches_what_is_overhead_and_not_what_is_ahead() -> void:
	var targets: Array[Vector2] = [FROM + Vector2(100, 0), FROM + Vector2(30, -200)]
	assert_eq(_pick(Vector2.UP, targets), 1)


func test_nothing_to_catch() -> void:
	assert_eq(_pick(Vector2.LEFT, [] as Array[Vector2]), -1)
