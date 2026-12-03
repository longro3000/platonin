# ABOUTME: Tunable numbers that define how the player moves and jumps.
# ABOUTME: Edit resources/player_tuning.tres to change the game feel without touching code.
class_name MovementTuning
extends Resource

## Top horizontal speed in pixels per second.
@export var run_speed: float = 300.0
## Horizontal acceleration while on the ground and holding a direction.
@export var ground_accel: float = 2400.0
## Horizontal deceleration while on the ground with no direction held.
@export var ground_decel: float = 3000.0
## Horizontal acceleration while airborne and holding a direction.
@export var air_accel: float = 1600.0
## Horizontal deceleration while airborne with no direction held.
@export var air_decel: float = 800.0
## Downward acceleration in pixels per second squared.
@export var gravity: float = 2000.0
## Gravity multiplier applied while rising with the jump button released (short hops).
@export var jump_release_gravity_mult: float = 2.5
## Initial vertical velocity of a jump (negative is up).
@export var jump_velocity: float = -650.0
## Terminal falling speed.
@export var max_fall_speed: float = 900.0
## Seconds after leaving a ledge during which a jump is still allowed.
@export var coyote_time: float = 0.1
## Seconds a jump press is remembered before landing.
@export var jump_buffer_time: float = 0.12
