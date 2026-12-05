# ABOUTME: Unit tests for CrumbleTimer, the life of a crumbling plank floor: solid until stood on, shakes for a
# ABOUTME: moment, falls away, then comes back once its spot is clear.
extends GutTest

const DT := 1.0 / 60.0
const SHAKE := 0.5
const GONE := 2.0

var timer: CrumbleTimer


func before_each() -> void:
	timer = CrumbleTimer.new(SHAKE, GONE)


func _run(seconds: float, stood_on: bool, space_clear: bool = true) -> CrumbleTimer.State:
	var t := 0.0
	while t < seconds - 0.0001:
		timer.tick(DT, stood_on, space_clear)
		t += DT
	return timer.state


func test_stays_solid_until_stood_on() -> void:
	assert_eq(_run(5.0, false), CrumbleTimer.State.SOLID)


func test_shakes_as_soon_as_stood_on() -> void:
	assert_eq(_run(DT, true), CrumbleTimer.State.SHAKING)


func test_falls_once_the_shake_runs_out() -> void:
	_run(DT, true)
	assert_eq(_run(SHAKE - 2.0 * DT, true), CrumbleTimer.State.SHAKING)
	assert_eq(_run(2.0 * DT, true), CrumbleTimer.State.FALLEN)


func test_stepping_off_does_not_save_it() -> void:
	_run(DT, true)
	assert_eq(_run(SHAKE, false), CrumbleTimer.State.FALLEN)


func test_comes_back_after_a_while() -> void:
	_run(SHAKE + DT, true)
	assert_eq(_run(GONE - 2.0 * DT, false), CrumbleTimer.State.FALLEN)
	assert_eq(_run(2.0 * DT, false), CrumbleTimer.State.SOLID)


func test_waits_to_come_back_while_something_is_in_its_spot() -> void:
	_run(SHAKE + DT, true)
	assert_eq(_run(GONE + 1.0, false, false), CrumbleTimer.State.FALLEN)
	assert_eq(_run(DT, false, true), CrumbleTimer.State.SOLID)


func test_shake_progress_runs_from_zero_to_one() -> void:
	assert_eq(timer.shake_progress(), 0.0)
	_run(DT + SHAKE / 2.0, true)
	assert_almost_eq(timer.shake_progress(), 0.5, 0.05)
