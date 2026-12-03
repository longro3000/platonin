# ABOUTME: Pure attack-cycle logic for stationary enemies: idle -> telegraphed wind-up -> strike -> recover.
# ABOUTME: Also decides which way the enemy faces. No scene dependencies, so it is unit tested frame by frame.
class_name EnemyBrain
extends RefCounted

enum State { IDLE, WINDUP, ATTACK, RECOVER }

var tuning: EnemyTuning
var state: State = State.IDLE

var _timer: float = 0.0


func _init(enemy_tuning: EnemyTuning) -> void:
	tuning = enemy_tuning


## Advances the cycle. to_player is the player's position relative to the enemy (Vector2.INF if none).
## Returns &"strike" on the frame the attack begins, otherwise &"".
func tick(delta: float, to_player: Vector2) -> StringName:
	match state:
		State.IDLE:
			if in_reach(to_player):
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


## A hit staggers an unarmored enemy out of its wind-up.
func interrupt() -> void:
	if tuning.stagger_time > 0.0 and state == State.WINDUP:
		_enter(State.RECOVER, tuning.stagger_time)


func is_attacking() -> bool:
	return state == State.ATTACK


func pose() -> StringName:
	match state:
		State.WINDUP:
			return &"windup"
		State.ATTACK:
			return &"attack"
	return &"idle"


## Returns 1.0 (right) or -1.0 (left). Turns toward a visible player only while idle.
func facing(to_player: Vector2, current: float) -> float:
	if state != State.IDLE or absf(to_player.x) > tuning.sight_range or to_player.x == 0.0:
		return current
	return signf(to_player.x)


func _enter(next: State, seconds: float) -> void:
	state = next
	_timer = seconds
