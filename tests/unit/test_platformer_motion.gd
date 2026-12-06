# ABOUTME: Unit tests for PlatformerMotion, the pure movement rules of the player.
# ABOUTME: Covers running, gravity, variable jump, coyote time, jump buffer, jump reach, dashes, wall slides and wall jumps.
extends GutTest

const DT := 1.0 / 60.0

var tuning: MovementTuning
var motion: PlatformerMotion


func before_each() -> void:
	tuning = MovementTuning.new()
	motion = PlatformerMotion.new(tuning)


func _step(velocity: Vector2, input_dir: float, jump_pressed: bool, jump_held: bool, on_floor: bool) -> Vector2:
	return motion.step(velocity, input_dir, jump_pressed, jump_held, on_floor, DT)


func _dash(velocity: Vector2, input_dir: float, on_floor: bool, facing: float = 1.0) -> Vector2:
	return motion.step(velocity, input_dir, false, false, on_floor, DT, true, facing)


## Horizontal distance covered by a held-right jump from flat ground until it comes back down to the same height.
## Starts at full run speed; with dash_first, the jump comes out of a ground dash.
func _jump_reach(dash_first: bool) -> float:
	var v := Vector2(tuning.run_speed, 0.0)
	if dash_first:
		v = _dash(v, 1.0, true)
	v = motion.step(v, 1.0, true, true, true, DT)
	var x := v.x * DT
	var y := v.y * DT
	while y < 0.0:
		v = motion.step(v, 1.0, false, true, false, DT)
		x += v.x * DT
		y += v.y * DT
	return x


# --- horizontal movement ---

func test_accelerates_toward_run_speed_on_ground() -> void:
	var v := _step(Vector2.ZERO, 1.0, false, false, true)
	assert_almost_eq(v.x, tuning.ground_accel * DT, 0.001)


func test_never_exceeds_run_speed() -> void:
	var v := Vector2.ZERO
	for i in 120:
		v = _step(v, 1.0, false, false, true)
	assert_almost_eq(v.x, tuning.run_speed, 0.001)


func test_moves_left_with_negative_input() -> void:
	var v := Vector2.ZERO
	for i in 120:
		v = _step(v, -1.0, false, false, true)
	assert_almost_eq(v.x, -tuning.run_speed, 0.001)


func test_decelerates_to_stop_without_overshooting() -> void:
	var v := Vector2(tuning.run_speed, 0.0)
	for i in 120:
		v = _step(v, 0.0, false, false, true)
	assert_eq(v.x, 0.0)


func test_air_acceleration_is_slower_than_ground() -> void:
	var ground := _step(Vector2.ZERO, 1.0, false, false, true)
	motion = PlatformerMotion.new(tuning)
	var air := _step(Vector2.ZERO, 1.0, false, false, false)
	assert_lt(air.x, ground.x)


# --- gravity ---

func test_gravity_pulls_down_when_airborne() -> void:
	var v := _step(Vector2.ZERO, 0.0, false, true, false)
	assert_almost_eq(v.y, tuning.gravity * DT, 0.001)


func test_fall_speed_is_capped() -> void:
	var v := Vector2.ZERO
	for i in 300:
		v = _step(v, 0.0, false, false, false)
	assert_almost_eq(v.y, tuning.max_fall_speed, 0.001)


func test_releasing_jump_while_rising_falls_back_faster() -> void:
	var rising := Vector2(0.0, -400.0)
	var held := _step(rising, 0.0, false, true, false)
	var released := _step(rising, 0.0, false, false, false)
	assert_gt(released.y, held.y)


# --- jumping ---

func test_jump_from_floor_sets_jump_velocity() -> void:
	var v := _step(Vector2.ZERO, 0.0, true, true, true)
	assert_almost_eq(v.y, tuning.jump_velocity, 0.001)


func test_cannot_jump_in_mid_air_without_ever_touching_floor() -> void:
	var v := _step(Vector2.ZERO, 0.0, true, true, false)
	assert_gt(v.y, 0.0)


func test_coyote_time_allows_jump_just_after_leaving_ledge() -> void:
	_step(Vector2.ZERO, 0.0, false, false, true)
	var v := _step(Vector2.ZERO, 0.0, false, false, false)
	v = _step(v, 0.0, true, true, false)
	assert_almost_eq(v.y, tuning.jump_velocity, 0.001)


func test_coyote_time_expires() -> void:
	_step(Vector2.ZERO, 0.0, false, false, true)
	var v := Vector2.ZERO
	var frames := int(ceil(tuning.coyote_time / DT)) + 1
	for i in frames:
		v = _step(v, 0.0, false, false, false)
	v = _step(v, 0.0, true, true, false)
	assert_gt(v.y, 0.0)


func test_coyote_time_does_not_grant_a_double_jump() -> void:
	var v := _step(Vector2.ZERO, 0.0, true, true, true)
	v = _step(v, 0.0, false, true, false)
	var before_second_press := v.y
	v = _step(v, 0.0, true, true, false)
	assert_gt(v.y, before_second_press)


func test_jump_buffer_fires_jump_on_landing() -> void:
	var v := _step(Vector2(0.0, 300.0), 0.0, true, true, false)
	v = _step(v, 0.0, false, true, true)
	assert_almost_eq(v.y, tuning.jump_velocity, 0.001)


func test_jump_buffer_expires() -> void:
	var v := _step(Vector2(0.0, 300.0), 0.0, true, true, false)
	var frames := int(ceil(tuning.jump_buffer_time / DT)) + 1
	for i in frames:
		v = _step(v, 0.0, false, true, false)
	v = _step(v, 0.0, false, true, true)
	assert_gte(v.y, 0.0)


func test_holding_jump_on_floor_does_not_auto_repeat() -> void:
	var v := _step(Vector2.ZERO, 0.0, true, true, true)
	for i in 60:
		v = _step(v, 0.0, false, true, false)
	v = _step(Vector2.ZERO, 0.0, false, true, true)
	assert_gte(v.y, 0.0)


# --- jump reach ---

## The chapter's widest pits are 140px wide: a plain running jump must fall short so they need a dash jump.
func test_running_jump_cannot_clear_a_wide_pit() -> void:
	assert_lt(_jump_reach(false), 140.0)


func test_shipped_running_jump_cannot_clear_a_wide_pit() -> void:
	tuning = load("res://resources/player_tuning.tres")
	motion = PlatformerMotion.new(tuning)
	assert_lt(_jump_reach(false), 140.0)


func test_running_jump_still_clears_a_short_gap() -> void:
	assert_gt(_jump_reach(false), 100.0)


func test_dash_jump_clears_a_wide_pit_with_room_to_spare() -> void:
	assert_gt(_jump_reach(true), 220.0)


func test_shipped_dash_jump_clears_a_wide_pit_with_room_to_spare() -> void:
	tuning = load("res://resources/player_tuning.tres")
	motion = PlatformerMotion.new(tuning)
	assert_gt(_jump_reach(true), 220.0)


func test_airborne_speed_settles_at_air_speed() -> void:
	var v := Vector2(tuning.run_speed, 0.0)
	for i in 60:
		v = _step(v, 1.0, false, true, false)
	assert_almost_eq(v.x, tuning.air_speed, 0.001)


# --- dash ---

func test_dash_moves_at_dash_speed_the_way_he_faces() -> void:
	var v := _dash(Vector2.ZERO, 0.0, true, -1.0)
	assert_eq(v.x, -tuning.dash_speed)
	assert_true(motion.is_dashing())


func test_dash_goes_the_way_he_is_steering() -> void:
	var v := _dash(Vector2.ZERO, 1.0, true, -1.0)
	assert_eq(v.x, tuning.dash_speed)


func test_ground_dash_lasts_its_dash_time_then_slows_to_running() -> void:
	var v := _dash(Vector2.ZERO, 1.0, true)
	var t := DT
	while motion.is_dashing():
		v = _step(v, 1.0, false, false, true)
		t += DT
	assert_almost_eq(t, tuning.dash_time, DT * 1.5)
	for i in 30:
		v = _step(v, 1.0, false, false, true)
	assert_almost_eq(v.x, tuning.run_speed, 0.001)


func test_ground_dash_holds_speed_without_steering() -> void:
	var v := _dash(Vector2.ZERO, 0.0, true)
	v = _step(v, 0.0, false, false, true)
	assert_eq(v.x, tuning.dash_speed)


func test_steering_back_cancels_a_dash() -> void:
	var v := _dash(Vector2.ZERO, 1.0, true)
	v = _step(v, -1.0, false, false, true)
	assert_false(motion.is_dashing())
	assert_lt(v.x, tuning.dash_speed)


func test_cannot_restart_a_dash_mid_dash_or_right_after() -> void:
	_dash(Vector2.ZERO, 1.0, true)
	_dash(Vector2(tuning.dash_speed, 0.0), 1.0, true)
	var t := 0.0
	while motion.is_dashing():
		_step(Vector2(tuning.dash_speed, 0.0), 1.0, false, false, true)
		t += DT
	assert_lt(t, tuning.dash_time, "a second press mid-dash does not extend it")
	_dash(Vector2(tuning.run_speed, 0.0), 1.0, true)
	assert_false(motion.is_dashing(), "cooling down")
	for i in int(tuning.dash_cooldown / DT) + 1:
		_step(Vector2(tuning.run_speed, 0.0), 1.0, false, false, true)
	_dash(Vector2(tuning.run_speed, 0.0), 1.0, true)
	assert_true(motion.is_dashing(), "ready again")


# --- air dash ---

func test_air_dash_flies_level() -> void:
	var v := _dash(Vector2(0.0, 200.0), 1.0, false)
	assert_true(motion.is_air_dashing())
	assert_eq(v, Vector2(tuning.dash_speed, 0.0))
	v = _step(v, 1.0, false, false, false)
	assert_eq(v.y, 0.0, "no gravity while air dashing")


func test_air_dash_lasts_its_air_dash_time_then_falls() -> void:
	var v := _dash(Vector2.ZERO, 1.0, false)
	var t := DT
	while motion.is_dashing():
		v = _step(v, 1.0, false, false, false)
		t += DT
	assert_almost_eq(t, tuning.air_dash_time, DT * 1.5)
	v = _step(v, 1.0, false, false, false)
	assert_gt(v.y, 0.0)


func test_only_one_air_dash_per_jump() -> void:
	_dash(Vector2.ZERO, 1.0, false)
	while motion.is_dashing():
		_step(Vector2.ZERO, 1.0, false, false, false)
	for i in 20:
		_step(Vector2.ZERO, 1.0, false, false, false)
	_dash(Vector2.ZERO, 1.0, false)
	assert_false(motion.is_dashing())


func test_landing_gives_the_air_dash_back() -> void:
	_dash(Vector2.ZERO, 1.0, false)
	while motion.is_dashing():
		_step(Vector2.ZERO, 1.0, false, false, false)
	for i in 20:
		_step(Vector2.ZERO, 1.0, false, false, true)
	_dash(Vector2.ZERO, 1.0, false)
	assert_true(motion.is_air_dashing())


# --- dash jump ---

func test_jumping_out_of_a_dash_carries_dash_speed_through_the_air() -> void:
	var v := _dash(Vector2.ZERO, 1.0, true)
	v = motion.step(v, 1.0, true, true, true, DT)
	assert_eq(v.y, tuning.jump_velocity)
	assert_true(motion.carries_dash())
	for i in 20:
		v = _step(v, 1.0, false, true, false)
	assert_almost_eq(v.x, tuning.dash_speed, 0.001)


func test_landing_ends_a_dash_jump() -> void:
	var v := _dash(Vector2.ZERO, 1.0, true)
	v = motion.step(v, 1.0, true, true, true, DT)
	v = _step(v, 1.0, false, true, false)
	v = _step(v, 1.0, false, false, true)
	assert_false(motion.carries_dash())
	for i in 30:
		v = _step(v, 1.0, false, false, true)
	assert_almost_eq(v.x, tuning.run_speed, 0.001)


func test_letting_go_mid_dash_jump_slows_down() -> void:
	var v := _dash(Vector2.ZERO, 1.0, true)
	v = motion.step(v, 1.0, true, true, true, DT)
	v = _step(v, 0.0, false, true, false)
	assert_lt(v.x, tuning.dash_speed)


func test_running_off_a_ledge_mid_dash_carries_dash_speed() -> void:
	var v := _dash(Vector2.ZERO, 1.0, true)
	v = _step(v, 1.0, false, false, false)
	assert_true(motion.carries_dash())
	for i in 10:
		v = _step(v, 1.0, false, false, false)
	assert_almost_eq(v.x, tuning.dash_speed, 0.001)


func test_plain_jump_does_not_carry_dash_speed() -> void:
	motion.step(Vector2(tuning.run_speed, 0.0), 1.0, true, true, true, DT)
	assert_false(motion.carries_dash())


# --- dash jump combo window: dash and jump pressed close together, in either order ---

## A ground dash, then frames more of it on the floor, then a jump press. Returns the velocity after the jump.
func _dash_then_jump(frames_between: int) -> Vector2:
	var v := _dash(Vector2(tuning.run_speed, 0.0), 1.0, true)
	for i in frames_between - 1:
		v = _step(v, 1.0, false, true, true)
	return motion.step(v, 1.0, true, true, true, DT)


## A jump from the floor at run speed, then frames in the air, then a dash press. Returns the velocity after it.
func _jump_then_dash(frames_between: int) -> Vector2:
	var v := motion.step(Vector2(tuning.run_speed, 0.0), 1.0, true, true, true, DT)
	for i in frames_between - 1:
		v = _step(v, 1.0, false, true, false)
	return motion.step(v, 1.0, false, true, false, DT, true, 1.0)


func test_the_shipped_combo_window_is_a_few_frames() -> void:
	var shipped: MovementTuning = load("res://resources/player_tuning.tres")
	assert_between(shipped.dash_jump_window, 0.08, 0.15)


func test_pressing_dash_and_jump_together_is_a_dash_jump() -> void:
	var v := motion.step(Vector2(tuning.run_speed, 0.0), 1.0, true, true, true, DT, true, 1.0)
	assert_eq(v.y, tuning.jump_velocity)
	assert_true(motion.carries_dash())


func test_a_jump_soon_after_a_dash_is_a_dash_jump() -> void:
	var v := _dash_then_jump(3)
	assert_eq(v.y, tuning.jump_velocity)
	assert_true(motion.carries_dash())


func test_a_jump_late_in_a_dash_is_a_plain_jump() -> void:
	var v := _dash_then_jump(10)
	assert_eq(v.y, tuning.jump_velocity, "he still jumps")
	assert_false(motion.carries_dash(), "but keeps no dash speed in the air")
	assert_false(motion.is_dashing())
	for i in 40:
		v = _step(v, 1.0, false, true, false)
	assert_almost_eq(v.x, tuning.air_speed, 0.001, "slowing to air speed like any jump")


func test_a_dash_soon_after_a_jump_is_a_dash_jump() -> void:
	var v := _jump_then_dash(3)
	assert_true(motion.carries_dash())
	assert_false(motion.is_air_dashing(), "no level air dash")
	assert_eq(v.x, tuning.dash_speed, "off at dash speed at once")
	assert_lt(v.y, 0.0, "still rising")
	for i in 20:
		v = _step(v, 1.0, false, true, false)
	assert_almost_eq(v.x, tuning.dash_speed, 0.001)


func test_a_dash_jump_from_either_order_keeps_the_air_dash() -> void:
	var v := _jump_then_dash(3)
	v = _step(v, 1.0, false, true, false)
	for i in 12:
		v = _step(v, 1.0, false, true, false)
	_dash(v, 1.0, false)
	assert_true(motion.is_air_dashing())


func test_a_dash_steered_the_other_way_soon_after_a_jump_dash_jumps_that_way() -> void:
	var v := motion.step(Vector2(tuning.run_speed, 0.0), 1.0, true, true, true, DT)
	v = _step(v, -1.0, false, true, false)
	v = motion.step(v, -1.0, false, true, false, DT, true, 1.0)
	assert_true(motion.carries_dash())
	assert_eq(v.x, -tuning.dash_speed)


func test_a_dash_late_after_a_jump_is_an_air_dash() -> void:
	var v := _jump_then_dash(10)
	assert_true(motion.is_air_dashing())
	assert_false(motion.carries_dash())
	assert_eq(v.y, 0.0, "flies level")


func test_a_jump_dash_combo_reaches_as_far_as_a_dash_jump() -> void:
	var dash_first := _jump_reach(true)
	motion = PlatformerMotion.new(tuning)
	var v := motion.step(Vector2(tuning.run_speed, 0.0), 1.0, true, true, true, DT)
	var x := v.x * DT
	var y := v.y * DT
	v = motion.step(v, 1.0, false, true, false, DT, true, 1.0)
	x += v.x * DT
	y += v.y * DT
	while y < 0.0:
		v = motion.step(v, 1.0, false, true, false, DT)
		x += v.x * DT
		y += v.y * DT
	assert_almost_eq(x, dash_first, 10.0)


func test_a_dash_after_a_wall_jump_is_always_an_air_dash() -> void:
	_on_wall(Vector2(0, 100), 1.0, false, 1.0)
	_on_wall(Vector2(0, 100), 1.0, true, 1.0)
	_dash(Vector2(-200, -500), -1.0, false)
	assert_true(motion.is_air_dashing())
	assert_false(motion.carries_dash())


# --- wall slide and wall jump ---

## One airborne frame touching a wall on wall_dir's side (1 = wall to the right, -1 = to the left).
func _on_wall(velocity: Vector2, input_dir: float, jump_pressed: bool, wall_dir: float) -> Vector2:
	return motion.step(velocity, input_dir, jump_pressed, true, false, DT, false, 1.0, wall_dir)


## Climbs a vertical shaft whose walls are `width` apart (between the walls' faces) by wall jumping from side to
## side, steering toward the far wall, for the given number of wall jumps. Returns the height gained (positive up).
## Hopmaru is 32px wide, so his center moves between the faces plus or minus 16.
func _climb_shaft(width: float, wall_jumps: int, use_tuning: MovementTuning = null) -> float:
	if use_tuning:
		motion = PlatformerMotion.new(use_tuning)
	var lo := 16.0
	var hi := width - 16.0
	var x := lo
	var y := 0.0
	var v := Vector2(0.0, 300.0)
	var target := -1.0  # start on the left wall, pressing into it
	var jumps := 0
	var best := 0.0
	for frame in 600:
		var wall := 0.0
		if x <= lo and target < 0.0:
			wall = -1.0
		elif x >= hi and target > 0.0:
			wall = 1.0
		var jump := wall != 0.0 and jumps < wall_jumps
		if jump:
			jumps += 1
		v = motion.step(v, target, jump, true, false, DT, false, target, wall)
		if jump:
			target = -target
		x = clampf(x + v.x * DT, lo, hi)
		y += v.y * DT
		best = minf(best, y)
		if jumps >= wall_jumps and v.y > 0.0:
			break
	return -best


func test_pressing_into_a_wall_while_falling_slides_slowly() -> void:
	var v := Vector2(0.0, 600.0)
	for i in 10:
		v = _on_wall(v, 1.0, false, 1.0)
	assert_almost_eq(v.y, tuning.wall_slide_speed, 0.001)


func test_no_wall_slide_without_pressing_into_the_wall() -> void:
	var v := _on_wall(Vector2(0.0, 600.0), 0.0, false, 1.0)
	assert_gt(v.y, tuning.wall_slide_speed)
	v = _on_wall(Vector2(0.0, 600.0), -1.0, false, 1.0)
	assert_gt(v.y, tuning.wall_slide_speed, "pressing away from the wall")


func test_wall_slide_does_not_slow_a_rise() -> void:
	var v := _on_wall(Vector2(0.0, -400.0), 1.0, false, 1.0)
	assert_lt(v.y, -300.0)
	assert_false(motion.is_wall_sliding())


func test_reports_wall_sliding() -> void:
	_on_wall(Vector2(0.0, 400.0), 1.0, false, 1.0)
	assert_true(motion.is_wall_sliding())
	motion.step(Vector2(0.0, 400.0), 1.0, false, false, true, DT, false, 1.0, 1.0)
	assert_false(motion.is_wall_sliding(), "not on the floor")


func test_wall_jump_kicks_off_away_from_the_wall_and_up() -> void:
	var v := _on_wall(Vector2(0.0, 100.0), 1.0, true, 1.0)
	assert_almost_eq(v.x, -tuning.wall_jump_push, 0.001)
	assert_almost_eq(v.y, tuning.wall_jump_velocity, 0.001)
	motion = PlatformerMotion.new(tuning)
	v = _on_wall(Vector2(0.0, 100.0), -1.0, true, -1.0)
	assert_almost_eq(v.x, tuning.wall_jump_push, 0.001, "off a wall on the left: kicks right")


func test_steering_is_locked_briefly_after_a_wall_jump() -> void:
	var v := _on_wall(Vector2(0.0, 100.0), 1.0, true, 1.0)
	var frames := int(tuning.wall_jump_lock_time / DT) - 1
	for i in frames:
		v = motion.step(v, 1.0, false, true, false, DT)
	assert_almost_eq(v.x, -tuning.wall_jump_push, 0.001, "holding back toward the wall does nothing yet")
	for i in 4:
		v = motion.step(v, 1.0, false, true, false, DT)
	assert_gt(v.x, -tuning.wall_jump_push, "then steering works again")


func test_wall_jump_still_works_just_after_letting_go_of_the_wall() -> void:
	_on_wall(Vector2(0.0, 100.0), 1.0, false, 1.0)
	var v := motion.step(Vector2(0.0, 100.0), -1.0, true, true, false, DT)
	assert_almost_eq(v.y, tuning.wall_jump_velocity, 0.001)


func test_wall_grace_expires() -> void:
	_on_wall(Vector2(0.0, 100.0), 1.0, false, 1.0)
	var frames := int(tuning.wall_coyote_time / DT) + 2
	for i in frames:
		motion.step(Vector2(0.0, 100.0), 0.0, false, false, false, DT)
	var v := motion.step(Vector2(0.0, 100.0), -1.0, true, true, false, DT)
	assert_gt(v.y, 0.0, "no jump")


func test_touching_a_wall_on_the_floor_jumps_normally() -> void:
	var v := motion.step(Vector2(0.0, 0.0), 1.0, true, true, true, DT, false, 1.0, 1.0)
	assert_almost_eq(v.y, tuning.jump_velocity, 0.001)
	assert_gte(v.x, 0.0, "no kick off the wall")


func test_wall_jump_gives_the_air_dash_back() -> void:
	var v := motion.step(Vector2(0.0, 0.0), 0.0, true, true, true, DT)
	for i in 10:  # past the dash jump window, so the dash below is an air dash
		v = _step(v, 0.0, false, true, false)
	_dash(v, 1.0, false)
	for i in 30:  # past the air dash and its cooldown
		v = _step(v, 1.0, false, true, false)
	assert_false(motion.is_dashing())
	v = _dash(v, 1.0, false)
	assert_false(motion.is_air_dashing(), "used up")
	v = _on_wall(v, 1.0, true, 1.0)
	v = _dash(v, -1.0, false)
	assert_true(motion.is_air_dashing())


func test_wall_jumping_between_close_walls_climbs() -> void:
	assert_gt(_climb_shaft(112.0, 6), 400.0)


func test_shipped_wall_jumps_climb_the_level_shafts() -> void:
	var shipped: MovementTuning = load("res://resources/player_tuning.tres")
	assert_gt(_climb_shaft(112.0, 6, shipped), 400.0)


func test_each_wall_jump_adds_height() -> void:
	var two := _climb_shaft(112.0, 2)
	motion = PlatformerMotion.new(tuning)
	var four := _climb_shaft(112.0, 4)
	assert_gt(four, two + 100.0)


# --- spear charge (a ground dash started over) ---

func test_restarting_a_ground_dash_gives_it_its_whole_time_again() -> void:
	var v := _dash(Vector2.ZERO, 1.0, true)
	for i in 6:
		v = _step(v, 1.0, false, false, true)
	assert_true(motion.restart_dash())
	var t := 0.0
	while motion.is_dashing():
		v = _step(v, 1.0, false, false, true)
		t += DT
	assert_almost_eq(t, tuning.dash_time, DT * 1.5, "a full dash from the restart")


func test_only_a_ground_dash_can_be_restarted() -> void:
	assert_false(motion.restart_dash(), "not dashing")
	_dash(Vector2.ZERO, 1.0, false)
	assert_true(motion.is_air_dashing())
	assert_false(motion.restart_dash(), "an air dash")


# --- launches (a bending bamboo flinging him up) ---

## Height a launch of the given speed reaches above where it started, stepping from on_floor for the first frame
## (the bamboo flings him while he still stands on it). Holds jump the whole way when held is set, else never.
func _launch_height(speed: float, held: bool) -> float:
	motion.launch()
	var v := Vector2(0.0, -speed)
	var y := 0.0
	var on_floor := true
	var peak := 0.0
	while true:
		v = motion.step(v, 0.0, false, held, on_floor, DT)
		on_floor = false
		y += v.y * DT
		peak = minf(peak, y)
		if v.y >= 0.0:
			return -peak
	return -peak


func test_launch_speed_reaches_the_asked_height() -> void:
	var speed := motion.launch_speed(260.0)
	assert_almost_eq(_launch_height(speed, true), 260.0, 12.0)


func test_a_launch_rises_as_high_whether_jump_is_held_or_not() -> void:
	var speed := motion.launch_speed(260.0)
	var held := _launch_height(speed, true)
	motion = PlatformerMotion.new(tuning)
	var let_go := _launch_height(speed, false)
	assert_almost_eq(let_go, held, 1.0, "letting go of jump does not cut a launch short")


func test_a_jump_press_right_after_a_launch_does_not_turn_it_into_a_weaker_jump() -> void:
	motion.launch()
	var v := motion.step(Vector2(0.0, -1000.0), 0.0, true, true, true, DT)
	assert_lt(v.y, tuning.jump_velocity - 200.0, "still flying up at launch speed")


func test_after_the_peak_of_a_launch_jumps_work_as_usual() -> void:
	_launch_height(motion.launch_speed(200.0), false)
	var v := Vector2.ZERO
	for i in 3:
		v = _step(v, 0.0, false, false, true)
	v = _step(v, 0.0, true, true, true)
	assert_almost_eq(v.y, tuning.jump_velocity, 0.001)
	for i in 3:
		v = _step(v, 0.0, false, false, false)
	var rising := v.y
	v = _step(v, 0.0, false, false, false)
	assert_almost_eq(v.y - rising, tuning.gravity * tuning.jump_release_gravity_mult * DT, 0.01,
		"a plain jump is cut short again on letting go")
