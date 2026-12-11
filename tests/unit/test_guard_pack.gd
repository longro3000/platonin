# ABOUTME: Unit tests for GuardPack, the prison guards' turn rule: a guard may strike only while no living packmate
# ABOUTME: is winding up, thrusting or recovering, so one guard per pack attacks at a time.
extends GutTest

const IDLE := EnemyBrain.State.IDLE
const WINDUP := EnemyBrain.State.WINDUP
const ATTACK := EnemyBrain.State.ATTACK
const RECOVER := EnemyBrain.State.RECOVER


func test_any_guard_may_strike_when_no_packmate_is_attacking() -> void:
	assert_true(GuardPack.may_strike([IDLE, IDLE]))


func test_no_guard_may_strike_while_a_packmate_winds_up_strikes_or_recovers() -> void:
	assert_false(GuardPack.may_strike([WINDUP]), "a packmate winding up holds the turn")
	assert_false(GuardPack.may_strike([ATTACK]), "a packmate thrusting holds the turn")
	assert_false(GuardPack.may_strike([RECOVER]), "a packmate recovering still holds the turn")
	assert_false(GuardPack.may_strike([IDLE, RECOVER]), "one busy packmate is enough to hold it")


func test_a_lone_guard_may_always_strike() -> void:
	assert_true(GuardPack.may_strike([]))
