# ABOUTME: Unit tests for AmbushRules, a foe hiding in the mist: it wakes when Hopmaru comes within reach, swirls for
# ABOUTME: half a second, then steps out for good.
extends GutTest

## A distance well past the wake reach.
const FAR := 1000.0

var rules: AmbushRules


func before_each() -> void:
	rules = AmbushRules.new()


func test_a_hidden_foe_wakes_when_hopmaru_comes_within_reach() -> void:
	assert_eq(rules.state, AmbushRules.State.HIDDEN, "it starts hidden")
	rules.tick(0.25, FAR)
	assert_eq(rules.state, AmbushRules.State.HIDDEN, "Hopmaru far off wakes nothing")
	rules.tick(0.25, AmbushRules.WAKE_REACH + 1.0)
	assert_eq(rules.state, AmbushRules.State.HIDDEN, "nor just past its reach")
	rules.tick(0.25, AmbushRules.WAKE_REACH)
	assert_eq(rules.state, AmbushRules.State.SWIRLING, "at its reach the swirl starts")


func test_the_swirl_lasts_half_a_second_before_the_foe_steps_out() -> void:
	assert_eq(AmbushRules.SWIRL_TIME, 0.5)
	rules.tick(0.25, 0.0)
	assert_eq(rules.state, AmbushRules.State.SWIRLING)
	rules.tick(0.25, FAR)
	assert_eq(rules.state, AmbushRules.State.SWIRLING, "a quarter second in, still swirling, though Hopmaru went off")
	rules.tick(0.125, FAR)
	assert_eq(rules.state, AmbushRules.State.SWIRLING, "still swirling just short of half a second")
	rules.tick(0.125, FAR)
	assert_eq(rules.state, AmbushRules.State.OUT, "out once the swirl has played half a second")


func test_a_foe_out_stays_out() -> void:
	rules.tick(0.25, 0.0)
	rules.tick(AmbushRules.SWIRL_TIME, 0.0)
	assert_eq(rules.state, AmbushRules.State.OUT)
	for distance in [FAR, 0.0, AmbushRules.WAKE_REACH, FAR]:
		rules.tick(0.25, distance)
		assert_eq(rules.state, AmbushRules.State.OUT, "out, it never hides again")
