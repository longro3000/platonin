# ABOUTME: Pure bend of a springy bamboo stalk: STRAIGHT until stood on, BENDING down for bend_time, then a fling and
# ABOUTME: SPRINGING_BACK up; stepping off mid-bend springs it back with no fling. Unit tested frame by frame.
class_name BambooBend
extends RefCounted

enum State { STRAIGHT, BENDING, SPRINGING_BACK }

## Slack when comparing timers, so whole-frame durations aren't pushed a frame late by rounding.
const TIME_EPSILON := 0.0001

var bend_time: float
var depth: float
var spring_back_time: float
var state: State = State.STRAIGHT

## Seconds bent so far: 0 straight, bend_time fully bent.
var _bent: float = 0.0


func _init(bend_seconds: float, bend_depth: float, spring_back_seconds: float) -> void:
	bend_time = bend_seconds
	depth = bend_depth
	spring_back_time = spring_back_seconds


## Call once per frame. loaded: Hopmaru stands on the stalk's top. Returns &"fling" on the frame it flings him.
func tick(delta: float, loaded: bool) -> StringName:
	match state:
		State.STRAIGHT:
			if loaded:
				state = State.BENDING
				_bent = 0.0
		State.BENDING:
			if not loaded:
				state = State.SPRINGING_BACK
			else:
				_bent = minf(_bent + delta, bend_time)
				if _bent >= bend_time - TIME_EPSILON:
					state = State.SPRINGING_BACK
					return &"fling"
		State.SPRINGING_BACK:
			_bent = maxf(_bent - delta * bend_time / spring_back_time, 0.0)
			if _bent <= TIME_EPSILON:
				_bent = 0.0
				state = State.STRAIGHT
	return &""


## How far bent: 0 straight, 1 fully bent. Eases out, so the top sinks fast at first and comes to rest at full bend:
## a top still sinking at the fling would hand Hopmaru its downward speed as he leaves it.
func fraction() -> float:
	var t := _bent / bend_time
	return 1.0 - (1.0 - t) * (1.0 - t)


## Pixels the stalk's top has sunk below its straight height.
func dip() -> float:
	return depth * fraction()
