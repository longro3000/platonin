# ABOUTME: Unit tests for WardenBrain, the Gate Warden's fight: approach, telegraphed charge / slam / sweep, the wall crash
# ABOUTME: stun, front armor, the half-health roar into phase 2, defeat, and how lost runs make it tougher.
extends GutTest

const DT := 1.0 / 60.0
const LEFT := 100.0
const RIGHT := 1200.0

var tuning: WardenTuning
var brain: WardenBrain


func before_each() -> void:
	tuning = WardenTuning.new()
	brain = _brain(0)


func _brain(rage: int) -> WardenBrain:
	var made := WardenBrain.new(tuning, rage)
	made.arena_left = LEFT
	made.arena_right = RIGHT
	return made


## Ticks until the brain reaches a state (or gives up), returning every event seen on the way.
func _run_until(state: WardenBrain.State, x: float, player_x: float, hit_wall: bool = false,
		limit: float = 10.0) -> Array[StringName]:
	var seen: Array[StringName] = []
	var t := 0.0
	while brain.state != state and t < limit:
		seen.append_array(brain.tick(DT, x, player_x, hit_wall))
		t += DT
	return seen


## Seconds the brain stays in its current state.
func _time_in_state(x: float, player_x: float, hit_wall: bool = false) -> float:
	var start := brain.state
	var t := 0.0
	while brain.state == start and t < 10.0:
		brain.tick(DT, x, player_x, hit_wall)
		t += DT
	return t


func test_waits_until_the_fight_starts() -> void:
	assert_eq(brain.state, WardenBrain.State.WAITING)
	for i in 120:
		assert_eq(brain.tick(DT, 800, 300, false), [] as Array[StringName])
	assert_eq(brain.state, WardenBrain.State.WAITING)
	assert_eq(brain.speed_x(), 0.0)


func test_approaches_the_player_then_winds_up() -> void:
	brain.start()
	assert_eq(brain.state, WardenBrain.State.APPROACH)
	brain.tick(DT, 800, 300, false)
	assert_eq(brain.facing, -1.0)
	assert_lt(brain.speed_x(), 0.0, "walks toward the player")
	var events := _run_until(WardenBrain.State.WINDUP, 800, 300)
	assert_has(events, &"windup")


func test_stops_walking_when_close() -> void:
	brain.start()
	brain.tick(DT, 800, 800 - tuning.stop_distance + 10, false)
	assert_eq(brain.speed_x(), 0.0)


func test_far_away_the_first_move_is_a_charge_then_a_slam() -> void:
	brain.start()
	_run_until(WardenBrain.State.WINDUP, 800, 300)
	assert_eq(brain.move, WardenBrain.Move.CHARGE)
	var events := _run_until(WardenBrain.State.CHARGE, 800, 300)
	assert_has(events, &"charge")
	_run_until(WardenBrain.State.STUNNED, 800, 300, true)
	_run_until(WardenBrain.State.WINDUP, 800, 300)
	assert_eq(brain.move, WardenBrain.Move.SLAM)


func test_close_up_he_sweeps() -> void:
	brain.start()
	_run_until(WardenBrain.State.WINDUP, 800, 800 - tuning.sweep_trigger + 20)
	assert_eq(brain.move, WardenBrain.Move.SWEEP)
	var events := _run_until(WardenBrain.State.SWEEP, 800, 760)
	assert_has(events, &"sweep")
	assert_almost_eq(_time_in_state(800, 760), tuning.sweep_active_time, DT * 1.5)
	assert_eq(brain.state, WardenBrain.State.RECOVER)


func test_wind_ups_take_their_tuned_time() -> void:
	brain.start()
	_run_until(WardenBrain.State.WINDUP, 800, 300)
	assert_almost_eq(_time_in_state(800, 300), tuning.charge_windup, DT * 1.5)


func test_a_charge_runs_the_way_he_faced_until_a_wall() -> void:
	brain.start()
	_run_until(WardenBrain.State.CHARGE, 800, 300)
	assert_eq(brain.speed_x(), -tuning.charge_speed)
	for i in 30:
		brain.tick(DT, 800, 900, false)
	assert_eq(brain.speed_x(), -tuning.charge_speed, "a charge is committed, even if the player gets behind")
	var events := _run_until(WardenBrain.State.STUNNED, 800, 900, true, 0.1)
	assert_has(events, &"crash")


func test_a_wall_crash_stuns_him_for_the_stun_time() -> void:
	brain.start()
	_run_until(WardenBrain.State.CHARGE, 800, 300)
	brain.tick(DT, 800, 300, true)
	assert_eq(brain.state, WardenBrain.State.STUNNED)
	assert_eq(brain.speed_x(), 0.0)
	assert_almost_eq(_time_in_state(800, 300), tuning.stun_time, DT * 1.5)
	assert_eq(brain.state, WardenBrain.State.APPROACH)


func test_a_charge_that_never_meets_a_wall_still_ends() -> void:
	brain.start()
	_run_until(WardenBrain.State.CHARGE, 800, 300)
	assert_almost_eq(_time_in_state(800, 300), tuning.max_charge_time, DT * 1.5)


func test_a_slam_leaps_to_where_the_player_was_and_lands_with_a_wave() -> void:
	brain.start()
	_run_until(WardenBrain.State.CHARGE, 800, 300)
	_run_until(WardenBrain.State.APPROACH, 800, 300, true)
	_run_until(WardenBrain.State.WINDUP, 800, 500)
	var events := _run_until(WardenBrain.State.LEAP, 800, 500)
	assert_has(events, &"leap")
	var top := 0.0
	var t := 0.0
	while brain.state == WardenBrain.State.LEAP and t < 5.0:
		top = minf(top, brain.leap_offset().y)
		events = brain.tick(DT, 800, 200, false)
		t += DT
	assert_almost_eq(t, tuning.leap_time, DT * 1.5)
	assert_has(events, &"land")
	assert_almost_eq(top, -tuning.leap_height, 2.0)
	assert_eq(brain.leap_offset(), Vector2(500, 0), "lands where the player stood at take-off")


func test_a_leap_never_lands_outside_the_arena() -> void:
	brain.start()
	_run_until(WardenBrain.State.CHARGE, 800, 300)
	_run_until(WardenBrain.State.APPROACH, 800, 300, true)
	_run_until(WardenBrain.State.LEAP, 800, -500)
	_run_until(WardenBrain.State.SLAM_RECOVER, 800, -500)
	assert_eq(brain.leap_offset().x, LEFT + tuning.landing_margin)


func test_front_hits_are_armored_and_back_hits_are_not() -> void:
	brain.start()
	brain.tick(DT, 800, 300, false)
	assert_eq(brain.facing, -1.0)
	assert_eq(brain.damage_scale(1.0), tuning.front_damage_scale, "a hit travelling right meets his front")
	assert_eq(brain.damage_scale(-1.0), 1.0, "a hit travelling left lands on his back")


func test_stunned_he_takes_full_damage_from_any_side() -> void:
	brain.start()
	_run_until(WardenBrain.State.CHARGE, 800, 300)
	brain.tick(DT, 800, 300, true)
	assert_eq(brain.damage_scale(1.0), 1.0)
	assert_eq(brain.damage_scale(-1.0), 1.0)


func test_he_cannot_be_hurt_before_the_fight_or_while_roaring() -> void:
	assert_eq(brain.damage_scale(-1.0), 0.0)
	brain.start()
	brain.on_hp_changed(brain.max_hp() / 2, brain.max_hp())
	assert_eq(brain.state, WardenBrain.State.ROAR)
	assert_eq(brain.damage_scale(-1.0), 0.0)


func test_half_health_roars_into_phase_two_once() -> void:
	brain.start()
	assert_eq(brain.on_hp_changed(brain.max_hp() - 2, brain.max_hp()), &"")
	assert_eq(brain.phase, 1)
	assert_eq(brain.on_hp_changed(brain.max_hp() / 2, brain.max_hp()), &"roar")
	assert_eq(brain.phase, 2)
	assert_almost_eq(_time_in_state(800, 300), tuning.roar_time, DT * 1.5)
	assert_eq(brain.state, WardenBrain.State.APPROACH)
	assert_eq(brain.on_hp_changed(brain.max_hp() / 2 - 2, brain.max_hp()), &"", "only once")


func test_phase_two_wind_ups_are_shorter() -> void:
	brain.start()
	brain.on_hp_changed(brain.max_hp() / 2, brain.max_hp())
	assert_almost_eq(brain.windup_time(WardenBrain.Move.CHARGE), tuning.charge_windup * tuning.phase_two_windup_scale, 0.001)


func test_phase_two_charges_bounce_off_the_first_wall() -> void:
	brain.start()
	brain.on_hp_changed(brain.max_hp() / 2, brain.max_hp())
	_run_until(WardenBrain.State.CHARGE, 800, 300)
	assert_eq(brain.tick(DT, 800, 300, true), [&"bounce"] as Array[StringName])
	assert_eq(brain.state, WardenBrain.State.CHARGE)
	assert_eq(brain.facing, 1.0, "turned around")
	brain.tick(DT, 800, 300, false)
	assert_eq(brain.tick(DT, 800, 300, true), [&"crash"] as Array[StringName])
	assert_eq(brain.state, WardenBrain.State.STUNNED)


func test_after_a_bounce_the_charge_back_gets_its_full_time() -> void:
	brain.start()
	brain.on_hp_changed(brain.max_hp() / 2, brain.max_hp())
	_run_until(WardenBrain.State.CHARGE, 800, 300)
	var t := 0.0
	while t < tuning.max_charge_time * 0.75:
		brain.tick(DT, 800, 300, false)
		t += DT
	brain.tick(DT, 800, 300, true)
	assert_almost_eq(_time_in_state(800, 300), tuning.max_charge_time, DT * 1.5,
		"crossing the arena back has as long as the first run")


func test_phase_two_slams_send_a_second_wave() -> void:
	brain.start()
	brain.on_hp_changed(brain.max_hp() / 2, brain.max_hp())
	_run_until(WardenBrain.State.CHARGE, 800, 300)
	brain.tick(DT, 800, 300, true)
	brain.tick(DT, 800, 300, false)
	_run_until(WardenBrain.State.STUNNED, 800, 300, true)
	_run_until(WardenBrain.State.SLAM_RECOVER, 800, 300)
	var events := _run_until(WardenBrain.State.APPROACH, 800, 300)
	assert_has(events, &"wave")


func test_phase_one_slams_send_one_wave() -> void:
	brain.start()
	_run_until(WardenBrain.State.CHARGE, 800, 300)
	_run_until(WardenBrain.State.APPROACH, 800, 300, true)
	_run_until(WardenBrain.State.SLAM_RECOVER, 800, 300)
	var events := _run_until(WardenBrain.State.APPROACH, 800, 300)
	assert_does_not_have(events, &"wave")


func test_a_roar_during_a_leap_waits_for_the_landing() -> void:
	brain.start()
	_run_until(WardenBrain.State.CHARGE, 800, 300)
	_run_until(WardenBrain.State.APPROACH, 800, 300, true)
	_run_until(WardenBrain.State.LEAP, 800, 300)
	assert_eq(brain.on_hp_changed(brain.max_hp() / 2, brain.max_hp()), &"")
	assert_eq(brain.state, WardenBrain.State.LEAP)
	var events := _run_until(WardenBrain.State.ROAR, 800, 300)
	assert_has(events, &"land")
	assert_has(events, &"roar")


func test_zero_health_defeats_him_for_good() -> void:
	brain.start()
	assert_eq(brain.on_hp_changed(0, brain.max_hp()), &"defeated")
	assert_eq(brain.state, WardenBrain.State.DEFEATED)
	for i in 120:
		assert_eq(brain.tick(DT, 800, 300, false), [] as Array[StringName])
	assert_eq(brain.damage_scale(-1.0), 0.0)
	assert_eq(brain.speed_x(), 0.0)


func test_lost_runs_add_health_and_shorten_wind_ups() -> void:
	var angry := _brain(3)
	assert_eq(angry.max_hp(), roundi(tuning.max_hp * (1.0 + 3 * tuning.rage_hp_per_run)))
	assert_almost_eq(angry.windup_time(WardenBrain.Move.CHARGE),
		tuning.charge_windup * (1.0 - 3 * tuning.rage_windup_per_run), 0.001)


func test_rage_stops_at_the_cap() -> void:
	var furious := _brain(tuning.max_rage + 5)
	assert_eq(furious.rage, tuning.max_rage)
	assert_eq(furious.max_hp(), tuning.max_hp * 2, "at most double health")


func test_the_shipped_gate_warden_matches_the_design() -> void:
	var warden: WardenTuning = load("res://resources/gate_warden_tuning.tres")
	assert_eq(warden.display_name, "Gate Warden")
	assert_eq(warden.max_hp, 24)
	assert_eq(warden.front_damage_scale, 0.5)
	assert_eq(warden.stun_time, 1.6)
	assert_eq(warden.phase_two_windup_scale, 0.7)
	assert_eq(warden.max_rage, 10)
