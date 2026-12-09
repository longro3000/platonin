# ABOUTME: Unit tests for MonkGuard, the temple monk's guard rules: which of Hopmaru's attacks his front blocks, and
# ABOUTME: which break his guard. Pure; the monk scene applies them.
extends GutTest

## A hit pushes the way the striker faces, so a hit pushing left came from the right.
const FROM_FRONT := -1.0
const FROM_BEHIND := 1.0
const FACING_RIGHT := 1.0


func test_blocks_a_slash_from_his_front_while_aware() -> void:
	assert_true(MonkGuard.blocks(&"slash", FROM_FRONT, FACING_RIGHT, true, false))


func test_a_hit_from_behind_lands() -> void:
	assert_false(MonkGuard.blocks(&"slash", FROM_BEHIND, FACING_RIGHT, true, false))


func test_unaware_he_blocks_nothing() -> void:
	assert_false(MonkGuard.blocks(&"slash", FROM_FRONT, FACING_RIGHT, false, false))


func test_a_broken_guard_blocks_nothing() -> void:
	assert_false(MonkGuard.blocks(&"spear_charge", FROM_FRONT, FACING_RIGHT, true, true))


func test_the_hook_and_the_dive_strike_always_land() -> void:
	for kind in [&"hook", &"dive_strike"]:
		assert_false(MonkGuard.blocks(kind, FROM_FRONT, FACING_RIGHT, true, false), "%s lands" % kind)


func test_he_blocks_every_front_katana_kind_and_shuriken() -> void:
	for kind in [&"slash", &"spin", &"dash_slash", &"spear_charge", &"shuriken"]:
		assert_true(MonkGuard.blocks(kind, FROM_FRONT, FACING_RIGHT, true, false), "%s is blocked" % kind)


func test_a_hit_with_no_push_is_blocked() -> void:
	assert_true(MonkGuard.blocks(&"slash", 0.0, FACING_RIGHT, true, false))


func test_facing_left_guards_the_left() -> void:
	assert_true(MonkGuard.blocks(&"slash", 1.0, -1.0, true, false))
	assert_false(MonkGuard.blocks(&"slash", -1.0, -1.0, true, false))


func test_only_the_hook_breaks_his_guard() -> void:
	assert_true(MonkGuard.breaks_guard(&"hook"))
	for kind in [&"slash", &"spin", &"dash_slash", &"spear_charge", &"dive_strike", &"shuriken"]:
		assert_false(MonkGuard.breaks_guard(kind), "%s does not" % kind)
