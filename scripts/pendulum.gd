# ABOUTME: Pure motion of a swinging log: its rope angle over time (0 = straight down, positive = swung right),
# ABOUTME: where the log hangs from the anchor, and which way it is moving. Unit tested without a scene.
class_name Pendulum
extends RefCounted

var amplitude: float
var period: float
## Fraction of a period the swing is ahead by, so neighbouring logs can swing out of step.
var phase: float


func _init(amplitude_radians: float, period_seconds: float, phase_fraction: float) -> void:
	amplitude = amplitude_radians
	period = period_seconds
	phase = phase_fraction


func angle_at(time: float) -> float:
	return amplitude * sin(TAU * (time / period + phase))


## 1.0 while swinging right, -1.0 while swinging left (0.0 only at the exact turning points).
func direction_at(time: float) -> float:
	return signf(cos(TAU * (time / period + phase)))


## Where the log hangs relative to the anchor at the end of a rope of the given length.
func offset_at(time: float, rope_length: float) -> Vector2:
	return Vector2.DOWN.rotated(-angle_at(time)) * rope_length
