# ABOUTME: Unit tests for BambooBend, the bend of a springy bamboo stalk: it dips while stood on, flings once fully
# ABOUTME: bent, then springs back up; stepping off before then lets it spring back without a fling.
extends GutTest

const DT := 1.0 / 60.0
const BEND_TIME := 0.4
const DEPTH := 20.0
const BACK_TIME := 0.15

var bend: BambooBend


func before_each() -> void:
	bend = BambooBend.new(BEND_TIME, DEPTH, BACK_TIME)


## Ticks for the given seconds and returns how many flings happened.
func _run(seconds: float, loaded: bool) -> int:
	var flings := 0
	var t := 0.0
	while t < seconds - 0.0001:
		if bend.tick(DT, loaded) == &"fling":
			flings += 1
		t += DT
	return flings


func test_stands_straight_until_stood_on() -> void:
	assert_eq(_run(2.0, false), 0)
	assert_eq(bend.dip(), 0.0)
	assert_eq(bend.state, BambooBend.State.STRAIGHT)


func test_dips_deeper_the_longer_it_is_stood_on() -> void:
	_run(0.1, true)
	var early := bend.dip()
	_run(0.15, true)
	assert_gt(early, 0.0)
	assert_gt(bend.dip(), early)
	assert_lte(bend.dip(), DEPTH)


func test_flings_once_when_fully_bent() -> void:
	assert_eq(_run(BEND_TIME - 2.0 * DT, true), 0, "not yet")
	assert_eq(_run(3.0 * DT, true), 1, "flings at full bend")


func test_springs_back_up_after_the_fling() -> void:
	_run(BEND_TIME + DT, true)
	assert_eq(bend.state, BambooBend.State.SPRINGING_BACK)
	_run(BACK_TIME + DT, false)
	assert_eq(bend.dip(), 0.0)
	assert_eq(bend.state, BambooBend.State.STRAIGHT)


func test_stepping_off_before_the_fling_springs_it_back_without_one() -> void:
	_run(BEND_TIME / 2.0, true)
	assert_eq(_run(1.0, false), 0)
	assert_eq(bend.dip(), 0.0)


func test_it_bends_again_for_the_next_landing() -> void:
	_run(BEND_TIME + DT, true)
	_run(BACK_TIME + DT, false)
	assert_eq(_run(BEND_TIME + DT, true), 1)


func test_fraction_runs_from_straight_to_fully_bent() -> void:
	assert_eq(bend.fraction(), 0.0)
	_run(BEND_TIME, true)  # the first frame starts the bend, so this is one frame short of the fling
	assert_between(bend.fraction(), 0.8, 1.0)
