# ABOUTME: Pure back-and-forth route for a moving platform: pause, travel to the far end, pause, travel back, repeat.
# ABOUTME: offset_at(time) gives the offset from the start position; no scene dependencies, so it is unit tested.
class_name PlatformPath
extends RefCounted

var travel: Vector2
var speed: float
var pause: float


## travel is the offset from the start to the far end; speed is in pixels per second; pause is seconds at each end.
func _init(travel_offset: Vector2, travel_speed: float, end_pause: float) -> void:
	travel = travel_offset
	speed = travel_speed
	pause = end_pause


func moves() -> bool:
	return travel != Vector2.ZERO and speed > 0.0


## Seconds for one full round trip, pauses included.
func cycle_time() -> float:
	if not moves():
		return 0.0
	return 2.0 * (_leg_time() + pause)


func offset_at(time: float) -> Vector2:
	if not moves():
		return Vector2.ZERO
	var leg := _leg_time()
	var t := fmod(time, cycle_time())
	if t < pause:
		return Vector2.ZERO
	t -= pause
	if t < leg:
		return travel * (t / leg)
	t -= leg
	if t < pause:
		return travel
	t -= pause
	return travel * (1.0 - t / leg)


func _leg_time() -> float:
	return travel.length() / speed
