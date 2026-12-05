# ABOUTME: Pure timing for the dash shadow trail: when to drop the next shadow while dashing.
# ABOUTME: Has no scene dependencies so it can be unit tested frame by frame.
class_name Afterimages
extends RefCounted

## Slack when comparing timers, so an interval that is a whole number of frames isn't pushed a frame late by
## floating-point rounding.
const TIME_EPSILON := 0.0001

var spawn_interval: float
var life: float

## Seconds until the next shadow drops; 0 means the next dashing frame drops one.
var _until_next: float = 0.0


func _init(interval: float, shadow_life: float) -> void:
	spawn_interval = interval
	life = shadow_life


## Call once per frame. Returns true when a shadow should drop this frame (at most one per frame).
func tick(delta: float, dashing: bool) -> bool:
	if not dashing:
		_until_next = 0.0
		return false
	_until_next -= delta
	if _until_next > TIME_EPSILON:
		return false
	_until_next = spawn_interval
	return true
