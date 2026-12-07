# ABOUTME: Hopmaru's swing on a hook ring: a pendulum a rope's length from the ring, pulled down by gravity and pumped
# ABOUTME: higher with left / right. Its velocity is what he lets go with. Pure math, no nodes.
class_name HookSwing
extends RefCounted

## The ring's point, and the rope's length (fixed at the catch).
var anchor: Vector2
var length: float
## Radians from straight down, positive toward +x, and how fast that changes.
var angle: float
var angular_velocity: float


## Catches the ring at anchor from `at`, moving with velocity: the part of it across the rope carries into the swing.
func _init(ring: Vector2, at: Vector2, velocity: Vector2) -> void:
	anchor = ring
	var offset := at - ring
	length = maxf(offset.length(), 1.0)
	angle = atan2(offset.x, offset.y)
	angular_velocity = velocity.dot(_tangent()) / length


## Advances the swing. input_dir (-1..1) pumps it along the swing's path by pump pixels per second squared.
func step(delta: float, input_dir: float, gravity: float, pump: float) -> void:
	var acceleration := -gravity / length * sin(angle) + input_dir * pump * _tangent().x / length
	# Semi-implicit Euler keeps the pendulum's energy steady frame after frame.
	angular_velocity += acceleration * delta
	angle += angular_velocity * delta


## Draws the rope in toward to_length at speed pixels per second (never letting it out).
func reel(delta: float, to_length: float, speed: float) -> void:
	if length > to_length:
		length = maxf(length - speed * delta, to_length)


## Where he hangs, in world space.
func position() -> Vector2:
	return anchor + length * Vector2(sin(angle), cos(angle))


## How fast he moves along the swing, in pixels per second: always across the rope.
func velocity() -> Vector2:
	return _tangent() * angular_velocity * length


## The unit direction of a growing angle: across the rope.
func _tangent() -> Vector2:
	return Vector2(cos(angle), -sin(angle))
