# ABOUTME: Unit tests for PlatformerMotion, the pure movement rules of the player.
# ABOUTME: Covers running, gravity, variable jump, coyote time, jump buffering, jump reach, dashes and dash jumps.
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
