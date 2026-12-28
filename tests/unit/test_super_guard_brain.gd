# ABOUTME: Unit tests for SuperGuardBrain, the Super Guard's fight: walk, telegraphed charge and thrust, the wall stun,
# ABOUTME: waiting under a ledge in phase 1, charging the wall in phase 2, stagger and waking into a charge, roar, rage.
extends GutTest

const DT := 1.0 / 60.0

var tuning: SuperGuardTuning
var brain: SuperGuardBrain


func before_each() -> void:
	tuning = SuperGuardTuning.new()
	brain = SuperGuardBrain.new(tuning, 0)


## Ticks until the brain reaches a state (or gives up), returning every event seen on the way.
func _run_until(state: SuperGuardBrain.State, x: float, player_x: float, side: int = 0, limit: float = 10.0) -> Array[StringName]:
	var seen: Array[StringName] = []
	var t := 0.0
	while brain.state != state and t < limit:
		seen.append_array(brain.tick(DT, x, player_x, side, false))
		t += DT
	return seen


## Seconds the brain stays in its current state.
func _time_in_state(x: float, player_x: float, side: int = 0) -> float:
	var start := brain.state
	var t := 0.0
	while brain.state == start and t < 10.0:
		brain.tick(DT, x, player_x, side, false)
		t += DT
	return t


func _enter_phase_two() -> void:
	brain.start()
	assert_eq(brain.on_hp_changed(8, 16), &"roar")
	_run_until(SuperGuardBrain.State.WALK, 800, 300)


func test_waits_until_started() -> void:
	assert_eq(brain.state, SuperGuardBrain.State.WAITING)
	for i in 120:
		assert_eq(brain.tick(DT, 800, 300, 0, false), [] as Array[StringName])
	assert_eq(brain.state, SuperGuardBrain.State.WAITING)
	brain.start()
	assert_eq(brain.state, SuperGuardBrain.State.WALK)


func test_charges_at_hopmaru_on_the_floor() -> void:
	brain.start()
	var seen := _run_until(SuperGuardBrain.State.CHARGE, 800, 1000)
	assert_eq(brain.state, SuperGuardBrain.State.CHARGE)
	assert_has(seen, &"charge")
	assert_gt(brain.speed_x(), 0.0)
	assert_eq(brain.charge_target_side(), 1)


func test_a_charge_ends_stunned_at_the_wall() -> void:
	brain.start()
	_run_until(SuperGuardBrain.State.CHARGE, 800, 300)
	assert_lt(brain.speed_x(), 0.0)
	var events := brain.tick(DT, 700, 300, 0, true)
	assert_has(events, &"wall_hit")
	assert_eq(brain.state, SuperGuardBrain.State.WALL_STUN)
	assert_eq(brain.speed_x(), 0.0)
	assert_almost_eq(_time_in_state(700, 300), tuning.wall_stun_time, 0.05)


func test_a_charge_that_meets_no_wall_ends_in_recovery() -> void:
	brain.start()
	_run_until(SuperGuardBrain.State.CHARGE, 800, 300)
	_run_until(SuperGuardBrain.State.RECOVER, 800, 300)
	assert_eq(brain.state, SuperGuardBrain.State.RECOVER)


func test_in_phase_one_he_waits_under_a_ledge() -> void:
	brain.start()
	var t := 0.0
	var walked := false
	while t < 6.0:
		brain.tick(DT, 800, 1000, 1, false)
		assert_ne(brain.state, SuperGuardBrain.State.WINDUP)
		assert_ne(brain.state, SuperGuardBrain.State.CHARGE)
		assert_ne(brain.state, SuperGuardBrain.State.THRUST_WINDUP)
		walked = walked or brain.speed_x() > 0.0
		t += DT
	assert_true(walked, "walks toward player_x")
	assert_eq(brain.facing, 1.0)
	brain.tick(DT, 1000, 1000, 1, false)
	assert_eq(brain.speed_x(), 0.0, "stands still once under him")


func test_in_phase_two_he_charges_the_wall_under_the_ledge() -> void:
	_enter_phase_two()
	assert_eq(brain.phase, 2)
	var seen := _run_until(SuperGuardBrain.State.CHARGE, 800, 1000, -1)
	assert_eq(brain.state, SuperGuardBrain.State.CHARGE)
	assert_has(seen, &"charge")
	assert_lt(brain.speed_x(), 0.0)
	assert_eq(brain.charge_target_side(), -1)


func test_thrusts_when_hopmaru_is_close_on_the_floor() -> void:
	brain.start()
	var close_x := 800.0 + tuning.thrust_trigger * 0.5
	_run_until(SuperGuardBrain.State.THRUST_WINDUP, 800, close_x)
	assert_eq(brain.state, SuperGuardBrain.State.THRUST_WINDUP)
	var seen := _run_until(SuperGuardBrain.State.THRUST, 800, close_x)
	assert_has(seen, &"thrust")
	_run_until(SuperGuardBrain.State.RECOVER, 800, close_x)
	assert_eq(brain.state, SuperGuardBrain.State.RECOVER)


func test_stagger_interrupts_and_lasts_stagger_time() -> void:
	brain.start()
	_run_until(SuperGuardBrain.State.WINDUP, 800, 300)
	brain.stagger()
	assert_eq(brain.state, SuperGuardBrain.State.STAGGERED)
	var t := 0.0
	while t + DT < tuning.stagger_time - 0.01:
		brain.tick(DT, 800, 300, 0, false)
		t += DT
	assert_eq(brain.state, SuperGuardBrain.State.STAGGERED)
	for i in 3:
		brain.tick(DT, 800, 300, 0, false)
	assert_true(brain.state in [SuperGuardBrain.State.RECOVER, SuperGuardBrain.State.WALK])


func test_stagger_is_ignored_while_waiting_or_defeated() -> void:
	brain.stagger()
	assert_eq(brain.state, SuperGuardBrain.State.WAITING)
	brain.start()
	brain.on_hp_changed(0, 16)
	brain.stagger()
	assert_eq(brain.state, SuperGuardBrain.State.DEFEATED)


func test_phase_two_starts_at_half_of_a_raged_maximum() -> void:
	var raged := SuperGuardBrain.new(tuning, 5)
	assert_eq(raged.max_hp(), 16 + roundi(16 * 0.1 * 5))
	assert_eq(raged.max_hp(), 24)
	raged.start()
	assert_eq(raged.on_hp_changed(13, 24), &"")
	assert_eq(raged.on_hp_changed(12, 24), &"roar")
	assert_eq(raged.state, SuperGuardBrain.State.ROAR)
	assert_eq(raged.phase, 2)


func test_phase_two_windups_are_quicker() -> void:
	brain.start()
	_run_until(SuperGuardBrain.State.WINDUP, 800, 300)
	var phase_one := _time_in_state(800, 300)
	assert_almost_eq(phase_one, tuning.charge_windup, 0.05)
	var other := SuperGuardBrain.new(tuning, 0)
	brain = other
	_enter_phase_two()
	_run_until(SuperGuardBrain.State.WINDUP, 800, 300)
	var phase_two := _time_in_state(800, 300)
	assert_almost_eq(phase_two, phase_one * tuning.phase_two_windup_scale, 0.05)


func test_rage_shortens_windups() -> void:
	brain = SuperGuardBrain.new(tuning, 10)
	brain.start()
	_run_until(SuperGuardBrain.State.WINDUP, 800, 300)
	assert_almost_eq(_time_in_state(800, 300), tuning.charge_windup * (1.0 - 10 * tuning.rage_windup_per_run), 0.05)


func test_defeated_at_zero() -> void:
	brain.start()
	assert_eq(brain.on_hp_changed(0, 16), &"defeated")
	assert_eq(brain.state, SuperGuardBrain.State.DEFEATED)
	assert_eq(brain.on_hp_changed(0, 16), &"")


# --- waking from a stagger into a charge ---

## Staggers him from a walk, then ticks through the stagger and his rest, returning every state he passes through.
func _stagger_and_rest(x: float, player_x: float, side: int) -> Array[SuperGuardBrain.State]:
	brain.stagger()
	var states: Array[SuperGuardBrain.State] = []
	var t := 0.0
	while brain.state in [SuperGuardBrain.State.STAGGERED, SuperGuardBrain.State.RECOVER] and t < 5.0:
		brain.tick(DT, x, player_x, side, false)
		states.append(brain.state)
		t += DT
	return states


func test_after_a_stagger_and_his_rest_he_winds_up_a_charge_at_the_wall_of_hopmarus_ledge() -> void:
	brain.start()
	var states := _stagger_and_rest(800, 700, -1)
	assert_has(states, SuperGuardBrain.State.RECOVER, "he rests after the stagger")
	assert_eq(brain.state, SuperGuardBrain.State.WINDUP, "then winds up at once, with no walk")
	assert_does_not_have(states, SuperGuardBrain.State.WALK)
	var seen := _run_until(SuperGuardBrain.State.CHARGE, 800, 700, -1)
	assert_has(seen, &"charge")
	assert_lt(brain.speed_x(), 0.0)
	assert_eq(brain.charge_target_side(), -1)


func test_in_phase_two_he_wakes_into_a_charge_at_the_wall_of_hopmarus_ledge_too() -> void:
	_enter_phase_two()
	_stagger_and_rest(800, 1300, 1)
	assert_eq(brain.state, SuperGuardBrain.State.WINDUP)
	_run_until(SuperGuardBrain.State.CHARGE, 800, 1300, 1)
	assert_gt(brain.speed_x(), 0.0)
	assert_eq(brain.charge_target_side(), 1)


func test_he_wakes_into_a_charge_at_hopmaru_on_the_floor_even_close_up() -> void:
	brain.start()
	var close_x := 800.0 - tuning.thrust_trigger * 0.5
	_stagger_and_rest(800, close_x, 0)
	assert_eq(brain.state, SuperGuardBrain.State.WINDUP, "a charge, not a thrust")
	_run_until(SuperGuardBrain.State.CHARGE, 800, close_x, 0)
	assert_lt(brain.speed_x(), 0.0, "at Hopmaru")


func test_the_wake_up_charge_heads_for_the_wall_hopmaru_reaches_during_its_wind_up() -> void:
	_enter_phase_two()
	_stagger_and_rest(800, 900, 0)
	assert_eq(brain.state, SuperGuardBrain.State.WINDUP)
	brain.tick(DT, 800, 1550, 1, false)
	_run_until(SuperGuardBrain.State.CHARGE, 800, 1550, 1)
	assert_gt(brain.speed_x(), 0.0)
	assert_eq(brain.charge_target_side(), 1)


func test_nothing_staggers_him_again_from_his_rest_until_the_wake_up_charge_ends() -> void:
	_enter_phase_two()
	brain.stagger()
	_run_until(SuperGuardBrain.State.RECOVER, 800, 700, -1)
	brain.stagger()
	assert_eq(brain.state, SuperGuardBrain.State.RECOVER, "his rest goes on")
	_run_until(SuperGuardBrain.State.WINDUP, 800, 700, -1)
	brain.stagger()
	assert_eq(brain.state, SuperGuardBrain.State.WINDUP, "his wind-up goes on")
	_run_until(SuperGuardBrain.State.CHARGE, 800, 700, -1)
	brain.stagger()
	assert_eq(brain.state, SuperGuardBrain.State.CHARGE, "his charge goes on")
	assert_has(brain.tick(DT, 700, 700, -1, true), &"wall_hit")
	brain.stagger()
	assert_eq(brain.state, SuperGuardBrain.State.STAGGERED, "stunned at the wall, a strike staggers him again")


func test_the_roar_ends_his_waking_so_after_it_he_walks_and_a_strike_staggers_him() -> void:
	brain.start()
	brain.stagger()
	_run_until(SuperGuardBrain.State.RECOVER, 800, 700, -1)
	assert_true(brain.is_waking(), "he rests, waking from the stagger")
	assert_eq(brain.on_hp_changed(8, 16), &"roar")
	assert_eq(brain.state, SuperGuardBrain.State.ROAR)
	assert_false(brain.is_waking(), "the roar ends his waking")
	_run_until(SuperGuardBrain.State.WALK, 800, 700, -1)
	assert_eq(brain.state, SuperGuardBrain.State.WALK, "after the roar he walks, with no wake-up charge")
	brain.stagger()
	assert_eq(brain.state, SuperGuardBrain.State.STAGGERED, "and a strike staggers him")


func test_a_wake_up_charge_that_meets_no_wall_lets_him_be_staggered_after_it() -> void:
	brain.start()
	_stagger_and_rest(800, 700, -1)
	_run_until(SuperGuardBrain.State.CHARGE, 800, 700, -1)
	_run_until(SuperGuardBrain.State.RECOVER, 800, 700, -1)
	brain.stagger()
	assert_eq(brain.state, SuperGuardBrain.State.STAGGERED)


func test_an_ordinary_wind_up_and_charge_can_still_be_staggered() -> void:
	brain.start()
	_run_until(SuperGuardBrain.State.WINDUP, 800, 300)
	brain.stagger()
	assert_eq(brain.state, SuperGuardBrain.State.STAGGERED)


## The stun-lock: a Hook loop back up takes about 67 frames, quicker than a stagger and a rest. Struck every 67 frames
## from a ledge in phase 2, he still starts a charge within a stagger, a rest and a wind-up of every stagger.
func test_strikes_every_67_frames_still_let_him_charge_after_every_stagger() -> void:
	_enter_phase_two()
	var within := int((tuning.stagger_time + SuperGuardBrain.RECOVER_TIME
		+ brain.windup_time(tuning.charge_windup)) * 60.0) + 3
	var staggered_at := -1
	var staggers := 0
	var charges := 0
	for frame in 2400:
		if frame % 67 == 0:
			var before := brain.state
			brain.stagger()
			if brain.state == SuperGuardBrain.State.STAGGERED and before != SuperGuardBrain.State.STAGGERED:
				assert_eq(staggered_at, -1, "frame %d: staggered again before the last stagger's charge" % frame)
				staggered_at = frame
				staggers += 1
		var events := brain.tick(DT, 700, 700, -1, brain.state == SuperGuardBrain.State.CHARGE)
		if events.has(&"charge"):
			charges += 1
			if staggered_at >= 0:
				var after := frame - staggered_at
				assert_lte(after, within, "the charge came %d frames after the stagger" % after)
				staggered_at = -1
		if staggered_at >= 0 and frame - staggered_at > within:
			fail_test("no charge within %d frames of the stagger at frame %d" % [within, staggered_at])
			return
	assert_gt(staggers, 5, "the strikes kept staggering him")
	var pending := 1 if staggered_at >= 0 else 0  # the last stagger's charge may still be due as the run ends
	assert_gte(charges + pending, staggers, "a charge after every stagger")
