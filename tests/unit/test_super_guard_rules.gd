# ABOUTME: Unit tests for SuperGuardRules, the Super Guard's armor: katana and hook-from-the-side are blocked,
# ABOUTME: shuriken chip him, and a hook from above hurts and staggers him.
extends GutTest

const KATANA_KINDS: Array[StringName] = [&"slash", &"spin", &"dash_slash", &"spear_charge", &"dive_strike"]


func test_katana_attacks_are_blocked_from_every_side() -> void:
	for kind in KATANA_KINDS:
		assert_true(SuperGuardRules.blocks(kind, false), "%s from the side" % kind)
		assert_true(SuperGuardRules.blocks(kind, true), "%s from above" % kind)


func test_a_side_hook_is_blocked_and_one_from_above_is_not() -> void:
	assert_true(SuperGuardRules.blocks(&"hook", false))
	assert_false(SuperGuardRules.blocks(&"hook", true))


func test_shuriken_chip_for_one() -> void:
	assert_false(SuperGuardRules.blocks(&"shuriken", false))
	assert_eq(SuperGuardRules.damage_for(&"shuriken", 1, false), 1)


func test_a_hook_from_above_does_full_damage_and_staggers() -> void:
	assert_eq(SuperGuardRules.damage_for(&"hook", 2, true), 2)
	assert_true(SuperGuardRules.staggers(&"hook", true))
	assert_false(SuperGuardRules.staggers(&"shuriken", false))
	assert_false(SuperGuardRules.staggers(&"hook", false))
