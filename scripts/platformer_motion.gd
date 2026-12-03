# ABOUTME: Pure platformer movement rules: run, gravity, variable jump, coyote time, jump buffer.
# ABOUTME: Has no scene dependencies so it can be unit tested frame by frame.
class_name PlatformerMotion
extends RefCounted

var tuning: MovementTuning

var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0


func _init(movement_tuning: MovementTuning) -> void:
	tuning = movement_tuning


## Returns the velocity for the next physics frame.
## jump_pressed is true only on the frame the button goes down; jump_held while it stays down.
func step(velocity: Vector2, input_dir: float, jump_pressed: bool, jump_held: bool, on_floor: bool, delta: float) -> Vector2:
	_update_timers(jump_pressed, on_floor, delta)

	var next := velocity
	next.x = _horizontal(velocity.x, input_dir, on_floor, delta)

	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		next.y = tuning.jump_velocity
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0
	else:
		next.y = _vertical(velocity.y, jump_held, delta)

	return next


func _update_timers(jump_pressed: bool, on_floor: bool, delta: float) -> void:
	if on_floor:
		_coyote_timer = tuning.coyote_time
	else:
		_coyote_timer -= delta

	if jump_pressed:
		_jump_buffer_timer = tuning.jump_buffer_time
	else:
		_jump_buffer_timer -= delta


func _horizontal(vx: float, input_dir: float, on_floor: bool, delta: float) -> float:
	var target := input_dir * tuning.run_speed
	var rate: float
	if input_dir != 0.0:
		rate = tuning.ground_accel if on_floor else tuning.air_accel
	else:
		rate = tuning.ground_decel if on_floor else tuning.air_decel
	return move_toward(vx, target, rate * delta)


func _vertical(vy: float, jump_held: bool, delta: float) -> float:
	var gravity := tuning.gravity
	if vy < 0.0 and not jump_held:
		gravity *= tuning.jump_release_gravity_mult
	return minf(vy + gravity * delta, tuning.max_fall_speed)
