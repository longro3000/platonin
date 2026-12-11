# ABOUTME: Pure enemy logic: the attack cycle (idle -> telegraphed wind-up -> strike -> recover), patrolling, chasing,
# ABOUTME: backing away, facing, and awareness (noticing only ahead). No scene dependencies, so it is unit tested.
class_name EnemyBrain
extends RefCounted

enum State { IDLE, WINDUP, ATTACK, RECOVER }

var tuning: EnemyTuning
var state: State = State.IDLE
## The x position the enemy patrols around. Moves to wherever the enemy loses sight of the player.
var home_x: float = 0.0

var _timer: float = 0.0
## Direction of the patrol walk: 1.0 right, -1.0 left.
var _patrol_dir: float = -1.0
## Whether the player was in sight on the previous move_speed call.
var _saw_player: bool = false
## True once it has noticed the player (or been hit), until it loses him. Unaware, it only notices him ahead of it.
var aware: bool = false
## While true, an idle enemy with the player in reach waits instead of winding up (a prison guard whose packmate
## holds the turn). A wind-up already started carries on.
var held: bool = false


func _init(enemy_tuning: EnemyTuning) -> void:
	tuning = enemy_tuning


## Advances the cycle. to_player is the player's position relative to the enemy (Vector2.INF if none).
## Returns &"strike" on the frame the attack begins, otherwise &"".
func tick(delta: float, to_player: Vector2) -> StringName:
	match state:
		State.IDLE:
			if in_reach(to_player) and not held:
				_enter(State.WINDUP, tuning.windup_time)
		State.WINDUP:
			_timer -= delta
			if _timer <= 0.0:
				_enter(State.ATTACK, tuning.active_time)
				return &"strike"
		State.ATTACK:
			_timer -= delta
			if _timer <= 0.0:
				_enter(State.RECOVER, tuning.cooldown)
		State.RECOVER:
			_timer -= delta
			if _timer <= 0.0:
				_enter(State.IDLE, 0.0)
	return &""


func in_reach(to_player: Vector2) -> bool:
	return absf(to_player.x) <= tuning.attack_range and absf(to_player.y) <= tuning.vertical_reach


## Filters what the enemy could see this frame (the player's offset on its platform with nothing in between, or
## Vector2.INF) through its awareness, given the way it faces (1.0 right, -1.0 left). Unaware, it notices him only
## ahead of it, on its eye line, within sight range; aware, it tracks him any way it faces until he is out of sight.
## Returns the offset it acts on, or Vector2.INF when it doesn't know where he is.
func observe(visible: Vector2, facing: float) -> Vector2:
	if visible == Vector2.INF:
		aware = false
		return Vector2.INF
	if aware:
		if sees(visible):
			return visible
		aware = false
		return Vector2.INF
	if notices(visible, facing):
		aware = true
		return visible
	return Vector2.INF


## True when an unaware enemy facing that way would notice the player at this offset.
func notices(to_player: Vector2, facing: float) -> bool:
	return to_player.x * facing >= 0.0 and absf(to_player.x) <= tuning.sight_range \
		and absf(to_player.y) <= tuning.eye_line


## Being hit makes it aware of the player.
func alert() -> void:
	aware = true


## A hit staggers an unarmored enemy out of its wind-up.
func interrupt() -> void:
	if tuning.stagger_time > 0.0 and state == State.WINDUP:
		_enter(State.RECOVER, tuning.stagger_time)


## A blow that staggers even an armored enemy (stagger_time aside): whatever it was doing, wind-up and strike included,
## it recovers for at least seconds before it can wind up again.
func stagger(seconds: float) -> void:
	var left := _timer if state == State.RECOVER else 0.0
	_enter(State.RECOVER, maxf(seconds, left))


func is_attacking() -> bool:
	return state == State.ATTACK


## Seconds left in the current state (0 while idle).
func time_left() -> float:
	return maxf(_timer, 0.0)


func pose() -> StringName:
	match state:
		State.WINDUP:
			return &"windup"
		State.ATTACK:
			return &"attack"
	return &"idle"


func sees(to_player: Vector2) -> bool:
	return absf(to_player.x) <= tuning.sight_range and absf(to_player.y) <= tuning.sight_height


## Horizontal speed in pixels per second (negative = left). x is the enemy's current position.
## Idle: chase a seen player until within attack range, otherwise patrol around home_x. Wind-up and attack: stand.
## Recover: ranged enemies back away from a player who is too close.
## Losing sight of the player makes the current position the new home_x.
func move_speed(to_player: Vector2, x: float) -> float:
	var seen := sees(to_player)
	if _saw_player and not seen:
		home_x = x
	_saw_player = seen
	var from_home := x - home_x
	match state:
		State.IDLE:
			if sees(to_player):
				return 0.0 if absf(to_player.x) <= tuning.attack_range else signf(to_player.x) * tuning.chase_speed
			return _patrol_speed(from_home)
		State.RECOVER:
			if sees(to_player) and absf(to_player.x) < tuning.keep_away:
				return -signf(to_player.x) * tuning.chase_speed if to_player.x != 0.0 else 0.0
	return 0.0


## The enemy hit a wall or ledge while walking in direction dir; patrol the other way.
func patrol_blocked(dir: float) -> void:
	_patrol_dir = -signf(dir)


## Returns 1.0 (right) or -1.0 (left). While idle, turns toward a visible player, else toward where it walks.
func facing(to_player: Vector2, current: float, move_x: float = 0.0) -> float:
	if state != State.IDLE:
		return current
	if sees(to_player) and to_player.x != 0.0:
		return signf(to_player.x)
	if move_x != 0.0:
		return signf(move_x)
	return current


func _patrol_speed(from_home: float) -> float:
	if tuning.patrol_distance <= 0.0:
		return 0.0
	if from_home * _patrol_dir >= tuning.patrol_distance:
		_patrol_dir = -_patrol_dir
	return _patrol_dir * tuning.patrol_speed


func _enter(next: State, seconds: float) -> void:
	state = next
	_timer = seconds
