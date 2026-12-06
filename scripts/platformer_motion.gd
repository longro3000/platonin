# ABOUTME: Pure platformer movement rules: run, gravity, variable jump, coyote time, jump buffer, dashes, dash jumps
# ABOUTME: (dash and jump pressed close together), wall jumps and launches. No scene dependencies, so it is unit tested.
class_name PlatformerMotion
extends RefCounted

var tuning: MovementTuning

var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
## Seconds left in the current dash (0 = not dashing), its direction, and whether it started in the air.
var _dash_left: float = 0.0
var _dash_dir: float = 1.0
var _dash_in_air: bool = false
var _dash_cooldown: float = 0.0
var _air_dash_used: bool = false
## True from a dash jump (or running off a ledge mid ground dash) until landing: the air top speed is dash speed.
var _carry_dash: bool = false
## Seconds left in which a jump press turns the ground dash just started into a dash jump.
var _dash_combo_left: float = 0.0
## Seconds left in which a dash press turns the floor jump just made into a dash jump.
var _jump_combo_left: float = 0.0
## Seconds left in which a wall jump is allowed, and which side that wall is on (1 right, -1 left).
var _wall_timer: float = 0.0
var _wall_side: float = 0.0
## Seconds left in which steering is ignored after a wall jump.
var _wall_lock: float = 0.0
var _wall_sliding: bool = false
## True from a launch (a bending bamboo flinging him up) until the top of the rise: letting go of jump doesn't cut it
## short, and he can't jump off the ground he was flung from.
var _launched: bool = false


func _init(movement_tuning: MovementTuning) -> void:
	tuning = movement_tuning


## Returns the velocity for the next physics frame.
## jump_pressed and dash_pressed are true only on the frame the button goes down; jump_held while it stays down.
## facing (1 or -1) is the dash direction when no direction is held.
## wall_dir is the side of a wall the body is touching: 1 right, -1 left, 0 none.
func step(velocity: Vector2, input_dir: float, jump_pressed: bool, jump_held: bool, on_floor: bool, delta: float,
		dash_pressed: bool = false, facing: float = 1.0, wall_dir: float = 0.0) -> Vector2:
	_update_timers(jump_pressed, on_floor, delta)
	_update_wall(wall_dir, on_floor, delta)
	if _wall_lock > 0.0:
		input_dir = 0.0
	if on_floor:
		_carry_dash = false
		_air_dash_used = false
		_jump_combo_left = 0.0
		if _dash_in_air:
			_end_dash()
	var dash_jumped := false
	if dash_pressed:
		if not on_floor and _jump_combo_left > 0.0 and _dash_cooldown <= 0.0:
			_dash_jump_after_jump(input_dir, facing)
			dash_jumped = true
		else:
			_try_start_dash(input_dir, facing, on_floor)
	if is_dashing() and input_dir == -_dash_dir:
		_end_dash()

	var next := velocity
	if is_dashing() or dash_jumped:
		next.x = _dash_dir * tuning.dash_speed
	elif _wall_lock <= 0.0:
		next.x = _horizontal(velocity.x, input_dir, on_floor, delta)

	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		next.y = tuning.jump_velocity
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0
		if is_dashing() and not _dash_in_air:
			# Jumping soon after the dash began is a dash jump; later, the dash just ends and it's a plain jump.
			_carry_dash = _dash_combo_left > 0.0
			_end_dash()
		else:
			_jump_combo_left = tuning.dash_jump_window
	elif _jump_buffer_timer > 0.0 and _wall_timer > 0.0 and not on_floor:
		next = _wall_jump()
	elif is_air_dashing():
		next.y = 0.0
	else:
		next.y = _vertical(velocity.y, jump_held, delta)
	_wall_sliding = not on_floor and wall_dir != 0.0 and input_dir == wall_dir and next.y > 0.0 and not is_dashing()
	if _wall_sliding:
		next.y = minf(next.y, tuning.wall_slide_speed)

	_tick_dash(on_floor, delta)
	return next


func is_dashing() -> bool:
	return _dash_left > 0.0


## Starts a launch: the caller sets the upward velocity (see launch_speed). Until the rise tops out, letting go of
## jump doesn't cut it short, and a jump press can't replace it with a weaker jump.
func launch() -> void:
	_launched = true
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0
	_jump_combo_left = 0.0


## Upward speed (pixels per second) that rises height pixels under plain gravity.
func launch_speed(height: float) -> float:
	return sqrt(2.0 * tuning.gravity * height)


func is_air_dashing() -> bool:
	return is_dashing() and _dash_in_air


## True while pressing into a wall in the air and falling, so the fall is slowed.
func is_wall_sliding() -> bool:
	return _wall_sliding


## Starts a ground dash over with its whole dash time (the spear charge). Returns false when not ground dashing.
func restart_dash() -> bool:
	if not is_dashing() or _dash_in_air:
		return false
	_dash_left = tuning.dash_time
	return true


## True while a dash jump (or a dash off a ledge) keeps dash speed in the air.
func carries_dash() -> bool:
	return _carry_dash


func _try_start_dash(input_dir: float, facing: float, on_floor: bool) -> void:
	if is_dashing() or _dash_cooldown > 0.0 or (not on_floor and _air_dash_used):
		return
	_dash_dir = signf(input_dir) if input_dir != 0.0 else facing
	_dash_in_air = not on_floor
	_dash_left = tuning.air_dash_time if _dash_in_air else tuning.dash_time
	if _dash_in_air:
		_air_dash_used = true
		_carry_dash = false
	else:
		_dash_combo_left = tuning.dash_jump_window


## A dash pressed soon after a floor jump: instead of an air dash, the jump becomes a dash jump, off at dash speed
## the way he steers (or faces). Like a dash jump begun with the dash, it keeps the air dash for later.
func _dash_jump_after_jump(input_dir: float, facing: float) -> void:
	_dash_dir = signf(input_dir) if input_dir != 0.0 else facing
	_carry_dash = true
	_jump_combo_left = 0.0
	_dash_cooldown = tuning.dash_cooldown


func _tick_dash(on_floor: bool, delta: float) -> void:
	_dash_cooldown = maxf(_dash_cooldown - delta, 0.0)
	if not is_dashing():
		return
	if not _dash_in_air and not on_floor:
		_carry_dash = true  # ran off a ledge mid-dash
		_end_dash()
		return
	_dash_left -= delta
	if _dash_left <= 0.0:
		_end_dash()


func _end_dash() -> void:
	_dash_cooldown = tuning.dash_cooldown
	_dash_left = 0.0
	_dash_in_air = false


## Kicks off the wall last touched: away from it and up, with steering locked briefly. Gives the air dash back.
func _wall_jump() -> Vector2:
	_jump_buffer_timer = 0.0
	_jump_combo_left = 0.0
	_wall_timer = 0.0
	_wall_lock = tuning.wall_jump_lock_time
	_air_dash_used = false
	_carry_dash = false
	_launched = false
	if is_dashing():
		_end_dash()
	return Vector2(-_wall_side * tuning.wall_jump_push, tuning.wall_jump_velocity)


func _update_wall(wall_dir: float, on_floor: bool, delta: float) -> void:
	_wall_lock = maxf(_wall_lock - delta, 0.0)
	if on_floor:
		_wall_timer = 0.0
		_wall_lock = 0.0
	elif wall_dir != 0.0:
		_wall_timer = tuning.wall_coyote_time
		_wall_side = wall_dir
	else:
		_wall_timer -= delta


func _update_timers(jump_pressed: bool, on_floor: bool, delta: float) -> void:
	if on_floor and not _launched:
		_coyote_timer = tuning.coyote_time
	else:
		_coyote_timer -= delta

	if jump_pressed:
		_jump_buffer_timer = tuning.jump_buffer_time
	else:
		_jump_buffer_timer -= delta
	_dash_combo_left -= delta
	_jump_combo_left -= delta


func _horizontal(vx: float, input_dir: float, on_floor: bool, delta: float) -> float:
	var top := tuning.run_speed
	if not on_floor:
		top = tuning.dash_speed if _carry_dash else tuning.air_speed
	var target := input_dir * top
	var rate: float
	if input_dir == 0.0:
		rate = tuning.ground_decel if on_floor else tuning.air_decel
	elif not on_floor and absf(vx) > top and signf(vx) == signf(input_dir):
		rate = tuning.air_decel  # faster than the air allows (e.g. jumping from a run): ease down
	else:
		rate = tuning.ground_accel if on_floor else tuning.air_accel
	return move_toward(vx, target, rate * delta)


func _vertical(vy: float, jump_held: bool, delta: float) -> float:
	var gravity := tuning.gravity
	if vy < 0.0 and not jump_held and not _launched:
		gravity *= tuning.jump_release_gravity_mult
	var next := minf(vy + gravity * delta, tuning.max_fall_speed)
	if next >= 0.0:
		_launched = false
	return next
