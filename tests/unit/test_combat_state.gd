# ABOUTME: Unit tests for CombatState: cooldowns, the katana hit windows (slash, spin, two-strike dash slash), and poses.
# ABOUTME: Also pins the shuriken range to the 5-10 character lengths the design asks for.
extends GutTest

const DT := 1.0 / 60.0
const CHARACTER_LENGTH := 32.0

var tuning: CombatTuning
var combat: CombatState


func before_each() -> void:
	tuning = CombatTuning.new()
	combat = CombatState.new(tuning)


func _tick_for(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		combat.tick(DT)
		t += DT


func test_default_shuriken_range_is_5_to_10_character_lengths() -> void:
	assert_between(tuning.shuriken_range, 5.0 * CHARACTER_LENGTH, 10.0 * CHARACTER_LENGTH)


func test_shipped_tuning_shuriken_range_is_5_to_10_character_lengths() -> void:
	var shipped: CombatTuning = load("res://resources/combat_tuning.tres")
	assert_between(shipped.shuriken_range, 5.0 * CHARACTER_LENGTH, 10.0 * CHARACTER_LENGTH)


func test_can_slash_when_ready() -> void:
	assert_true(combat.try_slash())


func test_slash_opens_hit_window_that_closes() -> void:
	combat.try_slash()
	assert_true(combat.is_slashing())
	_tick_for(tuning.slash_active_time + DT)
	assert_false(combat.is_slashing())


func test_slash_blocked_during_cooldown() -> void:
	combat.try_slash()
	combat.tick(DT)
	assert_false(combat.try_slash())


func test_slash_ready_again_after_cooldown() -> void:
	combat.try_slash()
	_tick_for(tuning.slash_cooldown + DT)
	assert_true(combat.try_slash())


func test_throw_blocked_during_cooldown_then_ready() -> void:
	assert_true(combat.try_throw())
	assert_false(combat.try_throw())
	_tick_for(tuning.throw_cooldown + DT)
	assert_true(combat.try_throw())


func test_slash_and_throw_cooldowns_are_independent() -> void:
	combat.try_slash()
	assert_true(combat.try_throw())


func test_no_attack_pose_when_idle() -> void:
	assert_eq(combat.attack_pose(), &"")


func test_slash_pose_shows_then_ends() -> void:
	combat.try_slash()
	assert_eq(combat.attack_pose(), &"slash")
	_tick_for(tuning.slash_pose_time + DT)
	assert_eq(combat.attack_pose(), &"")


func test_throw_pose_replaces_slash_pose() -> void:
	combat.try_slash()
	combat.try_throw()
	assert_eq(combat.attack_pose(), &"throw")


func test_blocked_attack_does_not_restart_pose() -> void:
	combat.try_throw()
	_tick_for(tuning.throw_pose_time + DT)
	combat.try_throw()
	assert_eq(combat.attack_pose(), &"", "throw is still cooling down, so no new pose")


func test_spin_starts_a_spin_window_and_pose() -> void:
	assert_true(combat.try_spin())
	assert_true(combat.is_spinning())
	assert_false(combat.is_slashing(), "a spin is not a forward slash")
	assert_eq(combat.attack_pose(), &"spin")


func test_spin_window_lasts_its_active_time() -> void:
	combat.try_spin()
	_tick_for(tuning.spin_active_time + 0.02)
	assert_false(combat.is_spinning())


func test_spin_shares_the_katana_cooldown() -> void:
	assert_true(combat.try_spin())
	assert_false(combat.try_slash())
	assert_false(combat.try_spin())
	_tick_for(tuning.slash_cooldown + 0.02)
	assert_true(combat.try_spin())


func test_slash_is_not_a_spin() -> void:
	combat.try_slash()
	assert_false(combat.is_spinning())


## Which dash slash strike is live at each frame over the whole move.
func _strike_timeline() -> Array[int]:
	var timeline: Array[int] = []
	for i in 60:
		timeline.append(combat.dash_slash_strike())
		combat.tick(DT)
	return timeline


func test_dash_slash_starts_on_its_first_strike_with_its_own_pose() -> void:
	assert_true(combat.try_dash_slash())
	assert_eq(combat.dash_slash_strike(), 0)
	assert_eq(combat.attack_pose(), &"dash_slash")
	assert_false(combat.is_slashing(), "not a plain slash")
	assert_false(combat.is_spinning())
	assert_true(combat.is_dash_slashing())


func test_dash_slash_strikes_twice_with_a_gap_between() -> void:
	combat.try_dash_slash()
	var timeline := _strike_timeline()
	var first_gap := timeline.find(-1)
	var second := timeline.find(1)
	assert_gt(first_gap, 0, "the first strike ends")
	assert_gt(second, first_gap, "the second strike comes after a gap")
	assert_false(timeline.slice(second).has(0), "no first strike after the second")
	assert_eq(timeline[-1], -1, "the move ends")
	assert_false(timeline.has(2), "exactly two strikes")


func test_dash_slash_shares_the_katana_cooldown() -> void:
	assert_true(combat.try_dash_slash())
	assert_false(combat.try_slash())
	assert_false(combat.try_dash_slash())
	_tick_for(tuning.dash_slash_cooldown + 0.02)
	assert_true(combat.try_slash())


func test_no_dash_slash_strike_when_idle_or_after_a_plain_slash() -> void:
	assert_eq(combat.dash_slash_strike(), -1)
	combat.try_slash()
	assert_eq(combat.dash_slash_strike(), -1)
	assert_false(combat.is_dash_slashing())


# --- spear charge ---

func test_a_spear_charge_lasts_as_long_as_it_is_told_with_its_own_pose() -> void:
	assert_true(combat.try_spear_charge(0.25))
	assert_true(combat.is_spear_charging())
	assert_eq(combat.attack_pose(), &"spear_charge")
	assert_false(combat.is_dash_slashing())
	assert_eq(combat.dash_slash_strike(), -1)
	_tick_for(0.25 - DT * 2.0)
	assert_true(combat.is_spear_charging(), "still running")
	_tick_for(DT * 3.0)
	assert_false(combat.is_spear_charging())


func test_a_spear_charge_shares_the_katana_cooldown() -> void:
	assert_true(combat.try_spear_charge(0.25))
	assert_false(combat.try_slash())
	assert_false(combat.try_spear_charge(0.25))
	_tick_for(tuning.spear_charge_cooldown + 0.02)
	assert_true(combat.try_slash())


func test_a_plain_slash_is_not_a_spear_charge() -> void:
	combat.try_slash()
	assert_false(combat.is_spear_charging())


# --- dive strike ---

func test_a_dive_strike_lasts_until_it_is_ended_with_its_own_pose() -> void:
	assert_true(combat.try_dive_strike())
	assert_true(combat.is_dive_striking())
	assert_eq(combat.attack_pose(), &"dive_strike")
	_tick_for(3.0)
	assert_true(combat.is_dive_striking(), "a plunge has no time limit: it lasts until the landing")
	assert_eq(combat.attack_pose(), &"dive_strike")
	assert_false(combat.is_slashing())
	assert_false(combat.is_spinning())
	combat.end_dive_strike()
	assert_false(combat.is_dive_striking())


func test_a_dive_strike_holds_its_pose_briefly_after_landing() -> void:
	combat.try_dive_strike()
	combat.end_dive_strike()
	assert_eq(combat.attack_pose(), &"dive_strike")
	_tick_for(tuning.dive_strike_land_time + 0.02)
	assert_eq(combat.attack_pose(), &"")


func test_a_dive_strike_shares_the_katana_cooldown() -> void:
	assert_false(combat.try_slash() and combat.try_dive_strike(), "not while the katana is busy")
	_tick_for(tuning.slash_cooldown + 0.02)
	assert_true(combat.try_dive_strike())
	assert_false(combat.try_slash(), "nothing else during the plunge")
	combat.end_dive_strike()
	assert_false(combat.try_slash())
	_tick_for(tuning.dive_strike_cooldown + 0.02)
	assert_true(combat.try_slash())


func test_ending_without_a_dive_strike_changes_nothing() -> void:
	combat.try_slash()
	combat.end_dive_strike()
	assert_true(combat.is_slashing())
