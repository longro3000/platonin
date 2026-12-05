# ABOUTME: Pure Gate Warden fight logic: approach, a telegraphed charge / slam / sweep, the stun after a wall crash, front armor,
# ABOUTME: the half-health roar into phase two, defeat, and rage from lost runs. Unit tested frame by frame.
class_name WardenBrain
extends RefCounted

enum State { WAITING, APPROACH, WINDUP, CHARGE, STUNNED, LEAP, SLAM_RECOVER, SWEEP, RECOVER, ROAR, DEFEATED }
enum Move { CHARGE, SLAM, SWEEP }

## Seconds of rest after a sweep or a charge that met no wall.
const RECOVER_TIME := 0.5
## Phase two starts once his health falls to this fraction of its maximum.
const PHASE_TWO_AT := Boss.PHASE_TWO_AT

var tuning: WardenTuning
## Lost runs against this boss, capped at tuning.max_rage.
var rage: int
var state: State = State.WAITING
var move: Move = Move.CHARGE
## 1.0 facing right, -1.0 facing left.
var facing: float = -1.0
var phase: int = 1
## The arena's inner walls; leaps land between them.
var arena_left: float = -INF
var arena_right: float = INF

var _timer: float = 0.0
var _next_far_move: Move = Move.CHARGE
var _bounces_left: int = 0
var _roar_pending: bool = false
var _second_wave_left: float = -1.0
var _leap_from: float = 0.0
var _leap_to: float = 0.0
## Whether the player is within stop_distance, so the approach stands still.
var _close: bool = false


func _init(boss_tuning: WardenTuning, lost_runs: int = 0) -> void:
	tuning = boss_tuning
	rage = clampi(lost_runs, 0, tuning.max_rage)


func max_hp() -> int:
	return roundi(tuning.max_hp * (1.0 + rage * tuning.rage_hp_per_run))


## Seconds of telegraph before a move, shorter in phase two and with rage.
func windup_time(which: Move) -> float:
	var base: float = [tuning.charge_windup, tuning.slam_windup, tuning.sweep_windup][which]
	var scale := tuning.phase_two_windup_scale if phase == 2 else 1.0
	return base * scale * (1.0 - rage * tuning.rage_windup_per_run)


## The fight begins: he starts walking toward the player.
func start() -> void:
	if state == State.WAITING:
		_enter(State.APPROACH, tuning.approach_time)


## Advances the fight. x and player_x are world x positions; hit_wall is whether his last move ran into a wall.
## Returns what happened this frame: &"windup", &"charge", &"bounce", &"crash", &"leap", &"land", &"wave", &"sweep",
## &"roar".
func tick(delta: float, x: float, player_x: float, hit_wall: bool) -> Array[StringName]:
	var events: Array[StringName] = []
	match state:
		State.APPROACH:
			_face(x, player_x)
			if _count_down(delta):
				_begin_move(x, player_x, events)
		State.WINDUP:
			_face(x, player_x)
			if _count_down(delta):
				_unleash(x, player_x, events)
		State.CHARGE:
			if hit_wall:
				if _bounces_left > 0:
					_bounces_left -= 1
					facing = -facing
					_timer = tuning.max_charge_time
					events.append(&"bounce")
				else:
					_enter(State.STUNNED, tuning.stun_time)
					events.append(&"crash")
			elif _count_down(delta):
				_enter(State.RECOVER, RECOVER_TIME)
		State.LEAP:
			if _count_down(delta):
				events.append(&"land")
				_enter(State.SLAM_RECOVER, tuning.slam_recover)
				_second_wave_left = tuning.second_wave_delay if phase == 2 else -1.0
				if _roar_pending:
					_roar()
					events.append(&"roar")
		State.SLAM_RECOVER:
			if _second_wave_left >= 0.0:
				_second_wave_left -= delta
				if _second_wave_left < 0.0:
					events.append(&"wave")
			if _count_down(delta):
				_enter(State.APPROACH, tuning.approach_time)
		State.SWEEP:
			if _count_down(delta):
				_enter(State.RECOVER, tuning.sweep_recover)
		State.STUNNED, State.RECOVER, State.ROAR:
			if _count_down(delta):
				_enter(State.APPROACH, tuning.approach_time)
	return events


## Horizontal speed he wants this frame (pixels per second). A leap is placed with leap_offset instead.
func speed_x() -> float:
	match state:
		State.APPROACH:
			return tuning.walk_speed * facing if not _close else 0.0
		State.CHARGE:
			return tuning.charge_speed * facing
	return 0.0


## During a leap: Vector2(world x, height above the floor as a negative y). After it: the landing spot.
func leap_offset() -> Vector2:
	if state != State.LEAP:
		return Vector2(_leap_to, 0.0)
	var t := 1.0 - _timer / tuning.leap_time
	return Vector2(lerpf(_leap_from, _leap_to, t), -4.0 * tuning.leap_height * t * (1.0 - t))


## Where the current (or last) leap lands.
func leap_target() -> float:
	return _leap_to


## Multiplier for a hit travelling from_direction (1 right, -1 left): 0 while he can't be hurt, full on his back or
## while stunned, front_damage_scale on his armored front.
func damage_scale(from_direction: float) -> float:
	match state:
		State.WAITING, State.ROAR, State.DEFEATED:
			return 0.0
		State.STUNNED:
			return 1.0
	return 1.0 if from_direction == facing else tuning.front_damage_scale


## Tells the brain his health changed. Returns &"roar" when it starts phase two, &"defeated" at 0, otherwise &"".
func on_hp_changed(hp: int, maximum: int) -> StringName:
	if state == State.DEFEATED:
		return &""
	if hp <= 0:
		_enter(State.DEFEATED, 0.0)
		return &"defeated"
	if phase == 1 and not _roar_pending and hp <= maximum * PHASE_TWO_AT:
		if state == State.LEAP:
			_roar_pending = true
			return &""
		_roar()
		return &"roar"
	return &""



func _face(x: float, player_x: float) -> void:
	var dx := player_x - x
	_close = absf(dx) < tuning.stop_distance
	if absf(dx) > 4.0:
		facing = signf(dx)


func _begin_move(x: float, player_x: float, events: Array[StringName]) -> void:
	if absf(player_x - x) < tuning.sweep_trigger:
		move = Move.SWEEP
	else:
		move = _next_far_move
		_next_far_move = Move.SLAM if move == Move.CHARGE else Move.CHARGE
	_enter(State.WINDUP, windup_time(move))
	events.append(&"windup")


func _unleash(x: float, player_x: float, events: Array[StringName]) -> void:
	match move:
		Move.CHARGE:
			_bounces_left = 1 if phase == 2 else 0
			_enter(State.CHARGE, tuning.max_charge_time)
			events.append(&"charge")
		Move.SLAM:
			_leap_from = x
			_leap_to = clampf(player_x, arena_left + tuning.landing_margin, arena_right - tuning.landing_margin)
			_enter(State.LEAP, tuning.leap_time)
			events.append(&"leap")
		Move.SWEEP:
			_enter(State.SWEEP, tuning.sweep_active_time)
			events.append(&"sweep")


func _roar() -> void:
	_roar_pending = false
	phase = 2
	_enter(State.ROAR, tuning.roar_time)


## Counts the state timer down; true once it runs out.
func _count_down(delta: float) -> bool:
	_timer -= delta
	return _timer <= 0.0


func _enter(next: State, seconds: float) -> void:
	state = next
	_timer = seconds
