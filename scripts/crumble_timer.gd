# ABOUTME: Pure timing for a crumbling plank floor: SOLID until stood on, SHAKING for shake_time, FALLEN for
# ABOUTME: gone_time, then SOLID again once nothing is in its spot. Unit tested frame by frame.
class_name CrumbleTimer
extends RefCounted

enum State { SOLID, SHAKING, FALLEN }

## Slack when comparing timers, so whole-frame durations aren't pushed a frame late by rounding.
const TIME_EPSILON := 0.0001

var shake_time: float
var gone_time: float
var state: State = State.SOLID

var _left: float = 0.0


func _init(shake_seconds: float, gone_seconds: float) -> void:
	shake_time = shake_seconds
	gone_time = gone_seconds


## Call once per frame. stood_on: the player is standing on the floor. space_clear: nothing is where the floor
## would come back.
func tick(delta: float, stood_on: bool, space_clear: bool) -> void:
	match state:
		State.SOLID:
			if stood_on:
				state = State.SHAKING
				_left = shake_time
		State.SHAKING:
			_left -= delta
			if _left <= TIME_EPSILON:
				state = State.FALLEN
				_left = gone_time
		State.FALLEN:
			_left -= delta
			if _left <= TIME_EPSILON and space_clear:
				state = State.SOLID


## How far through its shake the floor is: 0 when it starts (or when not shaking), 1 as it falls.
func shake_progress() -> float:
	if state != State.SHAKING:
		return 0.0
	return clampf(1.0 - _left / shake_time, 0.0, 1.0)
