# ABOUTME: Tunable numbers that define how the player moves and jumps.
# ABOUTME: Edit resources/player_tuning.tres to change the game feel without touching code.
class_name MovementTuning
extends Resource

## Top horizontal speed on the ground in pixels per second.
@export var run_speed: float = 300.0
## Top horizontal speed in the air after a plain jump or fall. Lower than run_speed, so a plain running jump falls
## short of wide pits that need a dash jump.
@export var air_speed: float = 180.0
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

@export_group("Dash")
## Horizontal speed of a dash, and the top air speed after jumping (or running off a ledge) out of a ground dash.
@export var dash_speed: float = 420.0
## Seconds a ground dash lasts.
@export var dash_time: float = 0.25
## Seconds an air dash lasts; it flies level, ignoring gravity. One per stay in the air.
@export var air_dash_time: float = 0.2
## Seconds after a dash ends before the next can start.
@export var dash_cooldown: float = 0.15
## Seconds within which dash and jump, pressed in either order, make one dash jump (a long jump at dash speed).
## Pressed further apart they are two moves: a short dash then a plain jump, or a short jump then an air dash.
@export var dash_jump_window: float = 0.1

@export_group("Wall")
## Top fall speed while pressing into a wall in the air.
@export var wall_slide_speed: float = 140.0
## Sideways speed a wall jump kicks off with, away from the wall.
@export var wall_jump_push: float = 280.0
## Vertical velocity of a wall jump (negative is up).
@export var wall_jump_velocity: float = -600.0
## Seconds after a wall jump during which steering is ignored, so the kick isn't cancelled by still holding toward
## the wall.
@export var wall_jump_lock_time: float = 0.16
## Seconds after leaving a wall during which a wall jump is still allowed.
@export var wall_coyote_time: float = 0.1
