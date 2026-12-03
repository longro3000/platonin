# ABOUTME: Unit tests for PlatformerMotion, the pure movement rules of the player.
# ABOUTME: Covers run acceleration, gravity, variable jump, coyote time and jump buffering.
extends GutTest

const DT := 1.0 / 60.0

var tuning: MovementTuning
var motion: PlatformerMotion


func before_each() -> void:
	tuning = MovementTuning.new()
	motion = PlatformerMotion.new(tuning)


func _step(velocity: Vector2, input_dir: float, jump_pressed: bool, jump_held: bool, on_floor: bool) -> Vector2:
	return motion.step(velocity, input_dir, jump_pressed, jump_held, on_floor, DT)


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
