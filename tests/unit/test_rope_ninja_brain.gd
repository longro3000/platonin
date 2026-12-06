# ABOUTME: Unit tests for RopeNinjaBrain, the rope ninja's fight rules: perched high on his rope until Hopmaru comes near,
# ABOUTME: a telegraphed wind-up, a swing down through the bottom and back, a dazed hang, a climb back up and a rest.
extends GutTest

const DT := 1.0 / 60.0

var tuning: RopeNinjaTuning
var brain: RopeNinjaBrain
## Hopmaru standing where the swing bottoms out (relative to the anchor), and far away.
var under: Vector2
var far := Vector2(-900, 0)


func before_each() -> void:
	tuning = RopeNinjaTuning.new()
	tuning.rope_length = 170.0
	tuning.swing_degrees = 65.0
	tuning.trigger_range = 220.0
	tuning.windup_time = 0.5
	tuning.swing_time = 0.8
	tuning.hang_time = 1.2
	tuning.climb_time = 0.7
	tuning.rest_time = 1.0
	tuning.perch_side = 1.0
	brain = RopeNinjaBrain.new(tuning)
	under = Vector2(0, tuning.rope_length)


## Ticks for the given seconds with Hopmaru at to_player; returns every event in order.
func _run(seconds: float, to_player: Vector2) -> Array[StringName]:
	var events: Array[StringName] = []
	var t := 0.0
	while t < seconds - 0.0001:
		var event := brain.tick(DT, to_player)
		if event != &"":
			events.append(event)
		t += DT
	return events


func _perch() -> Vector2:
	var a := deg_to_rad(tuning.swing_degrees)
	return Vector2(sin(a), cos(a)) * tuning.rope_length


# --- perched ---

func test_he_waits_perched_high_to_one_side_while_hopmaru_is_far() -> void:
	assert_eq(_run(3.0, far), [])
	assert_eq(brain.state, RopeNinjaBrain.State.PERCHED)
	assert_almost_eq(brain.offset().x, _perch().x, 0.01, "on the perch side")
	assert_almost_eq(brain.offset().y, _perch().y, 0.01)
	assert_lt(brain.offset().y, tuning.rope_length - 60.0, "well above the bottom of the swing")


func test_he_perches_on_the_other_side_when_told() -> void:
	tuning.perch_side = -1.0
	brain = RopeNinjaBrain.new(tuning)
	assert_almost_eq(brain.offset().x, -_perch().x, 0.01)


func test_hopmaru_coming_within_range_below_starts_the_wind_up() -> void:
	assert_eq(_run(DT, Vector2(-200, tuning.rope_length)), [&"windup"])
	assert_eq(brain.state, RopeNinjaBrain.State.WINDUP)


func test_hopmaru_far_above_or_below_the_swing_does_not_start_it() -> void:
	assert_eq(_run(1.0, Vector2(0, -60)), [], "above the anchor")
	assert_eq(_run(1.0, Vector2(0, tuning.rope_length + 200.0)), [], "far below the swing")


func test_he_never_starts_without_seeing_hopmaru() -> void:
	assert_eq(_run(1.0, Vector2.INF), [])


# --- the swing ---

func test_after_the_wind_up_he_swings() -> void:
	_run(DT, under)
	assert_eq(_run(tuning.windup_time, under), [&"swing"])
	assert_true(brain.is_swinging())


func test_the_wind_up_holds_him_on_the_perch() -> void:
	_run(DT, under)
	_run(tuning.windup_time - 2.0 * DT, under)
	assert_almost_eq(brain.offset().x, _perch().x, 0.01)


func test_the_swing_passes_through_the_bottom_to_the_far_side_and_ends_at_the_bottom() -> void:
	_run(DT + tuning.windup_time, under)
	var lowest := -INF
	var far_x := INF
	var t := 0.0
	while brain.is_swinging():
		brain.tick(DT, under)
		lowest = maxf(lowest, brain.offset().y)
		far_x = minf(far_x, brain.offset().x)
		t += DT
	assert_almost_eq(lowest, tuning.rope_length, 1.0, "bottoms out at full rope length")
	assert_almost_eq(far_x, -_perch().x, 4.0, "swings up to the far side")
	assert_almost_eq(t, tuning.swing_time * 1.5, 2.0 * DT, "a pass across and half a pass back")
	assert_eq(brain.state, RopeNinjaBrain.State.HANG)
	assert_almost_eq(brain.offset().x, 0.0, 0.5, "hangs at the bottom")


func test_he_stays_on_the_rope_the_whole_swing() -> void:
	_run(DT + tuning.windup_time, under)
	while brain.is_swinging():
		brain.tick(DT, under)
		assert_almost_eq(brain.offset().length(), tuning.rope_length, 0.5)


func test_only_the_swing_is_dangerous() -> void:
	assert_false(brain.is_swinging(), "perched")
	_run(DT, under)
	assert_false(brain.is_swinging(), "winding up")
	_run(tuning.windup_time, under)
	assert_true(brain.is_swinging())
	_run(tuning.swing_time * 1.5 + DT, under)
	assert_false(brain.is_swinging(), "hanging dazed")


# --- after the swing ---

func test_he_hangs_dazed_then_climbs_back_to_the_perch_and_rests() -> void:
	_run(DT + tuning.windup_time + tuning.swing_time * 1.5, under)
	assert_eq(brain.state, RopeNinjaBrain.State.HANG)
	assert_eq(_run(tuning.hang_time, under), [&"climb"])
	assert_eq(brain.state, RopeNinjaBrain.State.CLIMB)
	_run(tuning.climb_time, under)
	assert_eq(brain.state, RopeNinjaBrain.State.REST)
	assert_almost_eq(brain.offset().x, _perch().x, 0.5, "back on the perch")


func test_the_climb_rises_steadily() -> void:
	_run(DT + tuning.windup_time + tuning.swing_time * 1.5 + tuning.hang_time, under)
	var was := brain.offset().y
	_run(tuning.climb_time / 2.0, under)
	assert_lt(brain.offset().y, was)
	assert_gt(brain.offset().y, _perch().y)


func test_after_resting_he_swings_again_if_hopmaru_is_still_there() -> void:
	var cycle := DT + tuning.windup_time + tuning.swing_time * 1.5 + tuning.hang_time + tuning.climb_time
	_run(cycle, under)
	assert_eq(_run(tuning.rest_time - 2.0 * DT, under), [], "resting")
	assert_eq(_run(3.0 * DT, under), [&"windup"])


func test_dazed_and_climbing_he_faces_where_he_last_swung() -> void:
	_run(DT + tuning.windup_time, under)
	assert_eq(brain.facing(), -1.0, "swinging away from the perch side")
	_run(tuning.swing_time * 1.5, under)
	assert_eq(brain.facing(), -1.0)


func test_poses_follow_the_states() -> void:
	assert_eq(brain.pose(), &"perch")
	_run(DT, under)
	assert_eq(brain.pose(), &"windup")
	_run(tuning.windup_time, under)
	assert_eq(brain.pose(), &"swing")
	_run(tuning.swing_time * 1.5, under)
	assert_eq(brain.pose(), &"hang")
	_run(tuning.hang_time, under)
	assert_eq(brain.pose(), &"climb")
	_run(tuning.climb_time, under)
	assert_eq(brain.pose(), &"perch")


func test_time_left_counts_down_the_state() -> void:
	_run(DT, under)
	assert_almost_eq(brain.time_left(), tuning.windup_time, DT)
	_run(0.2, under)
	assert_almost_eq(brain.time_left(), tuning.windup_time - 0.2, DT)


# --- awareness: perched, he only notices Hopmaru ahead of his perch; behind it he can be caught unaware ---

func test_perched_he_is_unaware() -> void:
	assert_true(brain.is_unaware())


func test_he_never_notices_hopmaru_behind_his_perch() -> void:
	var perch := _perch()
	assert_eq(_run(1.0, Vector2(perch.x + 20.0, perch.y)), [], "just behind him, on his height")
	assert_true(brain.is_unaware())


func test_he_notices_hopmaru_just_ahead_of_his_perch() -> void:
	var perch := _perch()
	assert_eq(_run(DT, Vector2(perch.x - 20.0, perch.y)), [&"windup"])
	assert_false(brain.is_unaware())


func test_once_he_has_noticed_hopmaru_he_is_aware_until_he_perches_again() -> void:
	_run(DT, under)
	for state in [RopeNinjaBrain.State.WINDUP, RopeNinjaBrain.State.SWING, RopeNinjaBrain.State.HANG,
			RopeNinjaBrain.State.CLIMB, RopeNinjaBrain.State.REST]:
		assert_eq(brain.state, state)
		assert_false(brain.is_unaware(), "aware while %s" % RopeNinjaBrain.State.keys()[state])
		_run(brain.time_left() + DT, far)
	assert_eq(brain.state, RopeNinjaBrain.State.PERCHED)
	assert_true(brain.is_unaware())


func test_a_hit_on_his_perch_sets_him_winding_up() -> void:
	brain.alert()
	assert_eq(brain.state, RopeNinjaBrain.State.WINDUP)
	assert_eq(brain.time_left(), tuning.windup_time)


func test_a_hit_mid_fight_changes_nothing() -> void:
	_run(DT, under)
	_run(tuning.windup_time + DT, far)
	var left := brain.time_left()
	brain.alert()
	assert_eq(brain.state, RopeNinjaBrain.State.SWING)
	assert_eq(brain.time_left(), left)
