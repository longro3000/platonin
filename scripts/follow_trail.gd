# ABOUTME: Kasumi's trail: replays Hopmaru's recorded position, facing and motion pose `delay` seconds late, waits
# ABOUTME: `stop_gap` pixels to one side of him instead of walking into him, and blinks to him after a teleport.
class_name FollowTrail
extends RefCounted

## How fast (px/s) she makes up ground she lost waiting at the gap, on top of the trail's own speed.
const CATCH_UP_SPEED := 240.0
## Slack when matching a sample's time to the delayed moment, so float sums of frame steps still land on it.
const TIME_SLACK := 0.0001


class Sample:
	extends RefCounted
	var time: float
	var position: Vector2
	var facing_left: bool
	var pose: StringName

	func _init(at_time: float, at: Vector2, left: bool, motion_pose: StringName) -> void:
		time = at_time
		position = at
		facing_left = left
		pose = motion_pose


var _delay: float
var _stop_gap: float
var _blink_distance: float
## His samples, oldest first: only the newest one older than `delay` and those after it are kept.
var _samples: Array[Sample] = []
var _time: float = 0.0
## The point on his trail she replays right now, from the previous record.
var _trail_point: Vector2 = Vector2.ZERO
var _position: Vector2 = Vector2.ZERO
var _facing_left: bool = false
var _pose: StringName = &"idle"


func _init(delay: float = 0.5, stop_gap: float = 20.0, blink_distance: float = 48.0) -> void:
	_delay = delay
	_stop_gap = stop_gap
	_blink_distance = blink_distance


## Adds where he is now. True when this sample is a teleport (more than blink_distance from his last), after which she
## stands just behind his new spot and forgets the path that led to the old one. His first sample puts her just behind
## him the same way, but is no teleport.
func record(position: Vector2, facing_left: bool, pose: StringName, delta: float) -> bool:
	if _samples.is_empty():
		_start_at(position, facing_left, pose)
		return false
	if position.distance_to(_samples.back().position) > _blink_distance:
		_start_at(position, facing_left, pose)
		return true
	_time += delta
	_samples.append(Sample.new(_time, position, facing_left, pose))
	while _samples.size() > 1 and _samples[1].time <= _time - _delay + TIME_SLACK:
		_samples.pop_front()
	_replay(position, delta)
	return false


func position() -> Vector2:
	return _position


func facing_left() -> bool:
	return _facing_left


func pose() -> StringName:
	return _pose


## Forgets the trail: she stands stop_gap behind him (opposite his facing) and his trail starts here.
func _start_at(position: Vector2, facing_left: bool, pose: StringName) -> void:
	_samples = [Sample.new(_time, position, facing_left, pose)]
	_trail_point = position
	_position = position + Vector2(_stop_gap if facing_left else -_stop_gap, 0.0)
	_facing_left = facing_left
	_pose = pose


## Moves her to his trail point from `delay` ago. She keeps stop_gap to her side of him: a trail point nearer his x
## than that holds her at the gap (or where she stands, when he walked up to her). Ground she lost waiting she makes
## up at CATCH_UP_SPEED rather than in one jump.
func _replay(his_position: Vector2, delta: float) -> void:
	var moment := _sample_at(_time - _delay)
	var point := _point_at(_time - _delay)
	var target := point
	var waiting := absf(point.x - his_position.x) < _stop_gap
	if waiting:
		var side := signf(_position.x - his_position.x)
		if side == 0.0:
			side = 1.0 if moment.facing_left else -1.0
		var gap_x := his_position.x + side * _stop_gap
		var outside_gap := absf(_position.x - his_position.x) >= _stop_gap
		target = Vector2(gap_x if outside_gap else _position.x, point.y)
	var reach := point.distance_to(_trail_point) + CATCH_UP_SPEED * delta
	_position = _position.move_toward(target, reach)
	_trail_point = point
	_facing_left = moment.facing_left
	_pose = &"idle" if waiting and moment.pose == &"run" else moment.pose


## The newest sample at or before time (the oldest kept one when none is that old).
func _sample_at(time: float) -> Sample:
	var picked := _samples[0]
	for sample in _samples:
		if sample.time > time + TIME_SLACK:
			break
		picked = sample
	return picked


## His position at time, read between the two samples around it.
func _point_at(time: float) -> Vector2:
	for i in range(_samples.size() - 1):
		var before := _samples[i]
		var after := _samples[i + 1]
		if after.time > time + TIME_SLACK:
			if time <= before.time:
				return before.position
			var weight := (time - before.time) / (after.time - before.time)
			return before.position.lerp(after.position, weight)
	return _samples.back().position
