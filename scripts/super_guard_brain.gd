# ABOUTME: Pure Super Guard fight logic: walk, a telegraphed charge or thrust, the stun after a wall crash, waiting under
# ABOUTME: a ledge in phase 1 and charging its wall in phase 2, stagger then a wake-up charge, roar, defeat, rage.
# Every stagger ends the same way in both phases: after it and a short rest he winds up at once (no walk) and charges
# the wall of the ledge Hopmaru stands on, or at Hopmaru on the floor. Nothing staggers him again from that rest until
# the charge ends, so striking him again and again can't keep him from it.
class_name SuperGuardBrain
extends RefCounted

enum State { WAITING, WALK, WINDUP, CHARGE, WALL_STUN, THRUST_WINDUP, THRUST, RECOVER, STAGGERED, ROAR, DEFEATED }

## Seconds of rest after a thrust or a charge that met no wall.
const RECOVER_TIME := 0.5
## Phase two starts once his health falls to this fraction of its maximum.
const PHASE_TWO_AT := Boss.PHASE_TWO_AT

var tuning: SuperGuardTuning
## Lost runs against this boss, capped at tuning.max_rage.
var rage: int
var state: State = State.WAITING
## 1.0 facing right, -1.0 facing left.
var facing: float = -1.0
var phase: int = 1

var _timer: float = 0.0
## The wall side (-1 or 1) a charge heads for; 0 when he charges at Hopmaru on the floor.
var _ledge_side: int = 0
## The direction the current charge runs.
var _charge_dir: float = -1.0
## Whether the player is within stop_distance, so the walk stands still.
var _close: bool = false
## True from the rest after a stagger until the wake-up charge that follows it ends: nothing staggers him meanwhile.
var _waking: bool = false


func _init(boss_tuning: SuperGuardTuning, lost_runs: int = 0) -> void:
	tuning = boss_tuning
	rage = clampi(lost_runs, 0, tuning.max_rage)


func max_hp() -> int:
	return roundi(tuning.max_hp * (1.0 + rage * tuning.rage_hp_per_run))


## Seconds of telegraph before a move, shorter in phase two and with rage.
func windup_time(base: float) -> float:
	var scale := tuning.phase_two_windup_scale if phase == 2 else 1.0
	return base * scale * (1.0 - rage * tuning.rage_windup_per_run)


## The fight begins: he starts walking toward the player.
func start() -> void:
	if state == State.WAITING:
		_enter(State.WALK, tuning.walk_time)


## Advances the fight. x and player_x are world x positions; player_ledge_side is 0 with Hopmaru on the floor or in the
## air, -1 on a left-wall ledge and 1 on a right-wall ledge; hit_wall is whether his last move ran into a wall.
## Returns what happened this frame: &"charge", &"wall_hit", &"thrust", &"roar".
func tick(delta: float, x: float, player_x: float, player_ledge_side: int, hit_wall: bool) -> Array[StringName]:
	var events: Array[StringName] = []
	match state:
		State.WALK:
			_face(x, player_x)
			if _count_down(delta):
				_begin_move(x, player_x, player_ledge_side)
		State.WINDUP:
			if _waking and player_ledge_side != 0:
				_ledge_side = player_ledge_side  # a wake-up charge follows Hopmaru to whichever wall's ledge he reaches
			_face_charge(x, player_x)
			if _count_down(delta):
				_charge_dir = facing
				_enter(State.CHARGE, tuning.max_charge_time)
				events.append(&"charge")
		State.CHARGE:
			if hit_wall:
				_waking = false
				_enter(State.WALL_STUN, tuning.wall_stun_time)
				events.append(&"wall_hit")
			elif _count_down(delta):
				_waking = false
				_enter(State.RECOVER, RECOVER_TIME)
		State.THRUST_WINDUP:
			_face(x, player_x)
			if _count_down(delta):
				_enter(State.THRUST, tuning.thrust_active_time)
				events.append(&"thrust")
		State.THRUST:
			if _count_down(delta):
				_enter(State.RECOVER, tuning.thrust_recover)
		State.RECOVER:
			if _count_down(delta):
				if _waking:
					_wake(x, player_x, player_ledge_side)
				else:
					_enter(State.WALK, tuning.walk_time)
		State.WALL_STUN, State.ROAR:
			if _count_down(delta):
				_enter(State.WALK, tuning.walk_time)
		State.STAGGERED:
			if _count_down(delta):
				_waking = true
				_enter(State.RECOVER, RECOVER_TIME)
	return events


## Horizontal speed he wants this frame (pixels per second).
func speed_x() -> float:
	match state:
		State.WALK:
			return tuning.walk_speed * facing if not _close else 0.0
		State.CHARGE:
			return tuning.charge_speed * _charge_dir
	return 0.0


## A hook from above knocks him off balance for stagger_time, whatever he was doing, except while he wakes from the
## last stagger (its rest, then its charge's wind-up and run): a strike then still hurts him but doesn't stop him.
func stagger() -> void:
	if _waking or state in [State.WAITING, State.ROAR, State.DEFEATED, State.STAGGERED]:
		return
	_enter(State.STAGGERED, tuning.stagger_time)


## The wall (-1 left, 1 right) his next or current charge heads for: the ledge's wall, otherwise toward Hopmaru.
func charge_target_side() -> int:
	return _ledge_side if _ledge_side != 0 else int(signf(_charge_dir))


## Tells the brain his health changed. Returns &"roar" when it starts phase two, &"defeated" at 0, otherwise &"".
func on_hp_changed(hp: int, maximum: int) -> StringName:
	if state == State.DEFEATED:
		return &""
	if hp <= 0:
		_enter(State.DEFEATED, 0.0)
		return &"defeated"
	if phase == 1 and hp <= maximum * PHASE_TWO_AT:
		phase = 2
		_waking = false
		_enter(State.ROAR, tuning.roar_time)
		return &"roar"
	return &""


func _face(x: float, player_x: float) -> void:
	var dx := player_x - x
	_close = absf(dx) < tuning.stop_distance
	if absf(dx) > 4.0:
		facing = signf(dx)


## During a wind-up he turns to what he will charge at: the ledge's wall, otherwise Hopmaru.
func _face_charge(x: float, player_x: float) -> void:
	if _ledge_side != 0:
		facing = float(_ledge_side)
	else:
		_face(x, player_x)
		_charge_dir = facing


func _begin_move(x: float, player_x: float, player_ledge_side: int) -> void:
	_ledge_side = player_ledge_side
	if player_ledge_side != 0:
		if phase == 1:
			# He cannot reach a ledge, so he waits beneath it.
			_enter(State.WALK, tuning.walk_time)
		else:
			_charge_dir = float(player_ledge_side)
			_enter(State.WINDUP, windup_time(tuning.charge_windup))
	elif absf(player_x - x) < tuning.thrust_trigger:
		_enter(State.THRUST_WINDUP, windup_time(tuning.thrust_windup))
	else:
		_enter(State.WINDUP, windup_time(tuning.charge_windup))


## True from the rest after a stagger until the wake-up charge that follows it ends.
func is_waking() -> bool:
	return _waking


## Up from a stagger and his rest: a charge's wind-up at once, at the wall of Hopmaru's ledge, else at Hopmaru (even
## close up: no thrust).
func _wake(x: float, player_x: float, player_ledge_side: int) -> void:
	_ledge_side = player_ledge_side
	if player_ledge_side != 0:
		_charge_dir = float(player_ledge_side)
	else:
		_face(x, player_x)
		_charge_dir = facing
	_enter(State.WINDUP, windup_time(tuning.charge_windup))


## Counts the state timer down; true once it runs out.
func _count_down(delta: float) -> bool:
	_timer -= delta
	return _timer <= 0.0


func _enter(next: State, seconds: float) -> void:
	state = next
	_timer = seconds
