# ABOUTME: Pure rope ninja logic: PERCHED high on his rope until Hopmaru comes near below, WINDUP, SWING down through the
# ABOUTME: bottom and back, HANG dazed, CLIMB back to the perch, REST. No scene dependencies, so it is unit tested.
class_name RopeNinjaBrain
extends RefCounted

enum State { PERCHED, WINDUP, SWING, HANG, CLIMB, REST }

## Slack when comparing timers, so whole-frame durations aren't pushed a frame late by rounding.
const TIME_EPSILON := 0.0001
## The swing is a pass across and half a pass back, so it ends at the bottom.
const SWING_PASSES := 1.5

var tuning: RopeNinjaTuning
var state: State = State.PERCHED

var _left: float = 0.0
## Seconds into the current state.
var _in: float = 0.0


func _init(ninja_tuning: RopeNinjaTuning) -> void:
	tuning = ninja_tuning


## Advances the fight. to_player is Hopmaru's position relative to the anchor (Vector2.INF if unseen).
## Returns &"windup", &"swing" or &"climb" on the frame that state begins, otherwise &"".
func tick(delta: float, to_player: Vector2) -> StringName:
	_in += delta
	match state:
		State.PERCHED:
			if _in_trigger(to_player):
				_enter(State.WINDUP, tuning.windup_time)
				return &"windup"
		_:
			_left -= delta
			if _left <= TIME_EPSILON:
				return _next()
	return &""


func _next() -> StringName:
	match state:
		State.WINDUP:
			_enter(State.SWING, tuning.swing_time * SWING_PASSES)
			return &"swing"
		State.SWING:
			_enter(State.HANG, tuning.hang_time)
			return &"hang"
		State.HANG:
			_enter(State.CLIMB, tuning.climb_time)
			return &"climb"
		State.CLIMB:
			_enter(State.REST, tuning.rest_time)
		State.REST:
			_enter(State.PERCHED, 0.0)
	return &""


## He notices Hopmaru below the anchor, within range, and only ahead of his perch (the way he swings); Hopmaru
## behind the perch goes unnoticed.
func _in_trigger(to_player: Vector2) -> bool:
	if to_player == Vector2.INF:
		return false
	var ahead := (to_player.x - _on_rope(_perch_angle()).x) * facing() > 0.0
	return ahead and absf(to_player.x) <= tuning.trigger_range and to_player.y > 0.0 \
		and to_player.y <= tuning.rope_length + tuning.trigger_depth


## True while he waits on his perch, not having noticed Hopmaru: melee hits then land as sneak attacks.
func is_unaware() -> bool:
	return state == State.PERCHED


## A hit on his perch alerts him: he winds up at once. Mid-fight it changes nothing.
func alert() -> void:
	if state == State.PERCHED:
		_enter(State.WINDUP, tuning.windup_time)


## Where he is relative to the anchor.
func offset() -> Vector2:
	match state:
		State.SWING:
			return _on_rope(_perch_angle() * cos(PI * _in / tuning.swing_time))
		State.HANG:
			return _on_rope(0.0)
		State.CLIMB:
			return _on_rope(0.0).lerp(_on_rope(_perch_angle()), minf(_in / tuning.climb_time, 1.0))
	return _on_rope(_perch_angle())


## True while the swing's blade is out: the only time he is dangerous.
func is_swinging() -> bool:
	return state == State.SWING


## 1.0 right, -1.0 left: toward the side he swings to first, away from his perch.
func facing() -> float:
	return -signf(tuning.perch_side)


func pose() -> StringName:
	match state:
		State.WINDUP:
			return &"windup"
		State.SWING:
			return &"swing"
		State.HANG:
			return &"hang"
		State.CLIMB:
			return &"climb"
	return &"perch"


## Seconds left in the current state (0 while perched and waiting).
func time_left() -> float:
	return maxf(_left, 0.0)


func _perch_angle() -> float:
	return deg_to_rad(tuning.swing_degrees) * signf(tuning.perch_side)


## Position on the rope at an angle from straight down (positive = to the right).
func _on_rope(angle: float) -> Vector2:
	return Vector2(sin(angle), cos(angle)) * tuning.rope_length


func _enter(next: State, seconds: float) -> void:
	state = next
	_left = seconds
	_in = 0.0
