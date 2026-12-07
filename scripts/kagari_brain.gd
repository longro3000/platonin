# ABOUTME: Pure fight logic for Kagari the Canopy Hook: shuriken waves and ring-to-ring swings a jump slash can catch
# ABOUTME: (phase 1), a hook charge a timed dash crashes (phase 2), ground lunges and an anti-air slash (phase 3).
class_name KagariBrain
extends RefCounted

enum State { WAITING, CLING, FAN_WINDUP, WAVE_PAUSE, SWING, HOOK_WINDUP, LATCH, CHARGE, STUNNED, RETURN, ROAR, DROP,
	STALK, LUNGE_WINDUP, LUNGE, RISING_WINDUP, RISING, RECOVER, DEFEATED }

## Half his body's size; his position is its center.
const HALF := Vector2(16.0, 20.0)
## Seconds the beaten boss takes to drop to the floor.
const DEFEAT_FALL_TIME := 0.5
## While he is in one of these, a phase change waits for it to finish.
const UNSETTLED: Array[State] = [State.SWING, State.CHARGE, State.RETURN, State.DROP, State.LUNGE, State.RISING]
## The hits that land in phase three, and while he lies stunned in phase two: jump and dash attacks.
const OPENING_HITS: Array[StringName] = [&"spin", &"dash_slash", &"spear_charge", &"dive_strike"]

var tuning: KagariTuning
## Lost runs against this boss, capped at tuning.max_rage.
var rage: int
var state: State = State.WAITING
var phase: int = 1
## 1.0 facing right, -1.0 facing left.
var facing: float = -1.0
## The velocities of the stars in the wave just thrown.
var fan: Array[Vector2] = []

var _left: float = 0.0
var _right: float = 0.0
var _floor: float = 0.0
var _cling_y: float = 0.0
## The hook rings he swings from, left to right.
var _rings: Array[Vector2] = []
## The wall he clings to (or is heading for): 1.0 the right one, -1.0 the left one.
var _side: float = 1.0
var _on_wall: bool = true
var _pos: Vector2 = Vector2.ZERO
## Where a leap, fall or lunge set off from, and a leap's arc above the straight line between its ends.
var _from: Vector2 = Vector2.ZERO
var _arc: float = 0.0
var _timer: float = 0.0
## 0 for the small wave of shuriken, 1 for the big one.
var _wave: int = 0
var _roar_pending: bool = false
## True once a hit has landed on him during the current swing: flinching, he can't strike Hopmaru with it.
var _flinched: bool = false
var _next_phase: int = 1


func _init(boss_tuning: KagariTuning, lost_runs: int = 0) -> void:
	tuning = boss_tuning
	rage = clampi(lost_runs, 0, tuning.max_rage)


## The arena: its inner walls, its floor's top, the height he clings to the walls at, and the hook rings he swings
## from. Each ring's rope reaches down to his clinging height, so every arc bottoms out there.
func setup(arena_left: float, arena_right: float, floor_y: float, cling_y: float, rings: Array[Vector2]) -> void:
	_left = arena_left
	_right = arena_right
	_floor = floor_y
	_cling_y = cling_y
	_rings = rings.duplicate()
	_rings.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	_pos = _wall_point(_side)


## The arena's inner walls.
func arena_left() -> float:
	return _left


func arena_right() -> float:
	return _right


func max_hp() -> int:
	return roundi(tuning.max_hp * (1.0 + rage * tuning.rage_hp_per_run))


## A tell of `base` seconds, shorter after phase one and with rage.
func windup(base: float) -> float:
	return base * _haste()


## The fight begins: he clings to his wall, sizing Hopmaru up.
func start() -> void:
	if state == State.WAITING:
		_enter(State.CLING, tuning.cling_time * _haste())


## His center, in world space.
func position() -> Vector2:
	return _pos


## Seconds until the current state ends.
func time_left() -> float:
	return maxf(_timer, 0.0)


## Advances the fight. player is Hopmaru's center; player_on_floor and player_dashing say what he is doing. Returns what
## happened: &"fan_mark", &"fan", &"swing", &"cling", &"hook_mark", &"hook", &"charge", &"charge_hit", &"crash",
## &"roar", &"landed", &"lunge_mark", &"lunge", &"rising_mark", &"rising".
func tick(delta: float, player: Vector2, player_on_floor: bool, player_dashing: bool) -> Array[StringName]:
	var events: Array[StringName] = []
	match state:
		State.WAITING:
			pass
		State.CLING:
			_face(player.x)
			if _count_down(delta):
				if phase == 1:
					_wave = 0
					_wind_up_fan(events)
				else:
					_enter(State.HOOK_WINDUP, windup(tuning.hook_windup))
					events.append(&"hook_mark")
		State.FAN_WINDUP:
			_face(player.x)
			if _count_down(delta):
				_throw_fan(player)
				events.append(&"fan")
				_enter(State.WAVE_PAUSE, tuning.wave_pause)
		State.WAVE_PAUSE:
			if _count_down(delta):
				_wave += 1
				if phase >= 3:
					_enter(State.STALK, 0.0)
				elif _wave < 2:
					_wind_up_fan(events)
				else:
					_on_wall = false
					_flinched = false
					_enter(State.SWING, _swing_time())
					events.append(&"swing")
		State.SWING:
			if _count_down(delta):
				_side = -_side
				_cling(events)
		State.HOOK_WINDUP:
			_face(player.x)
			if _count_down(delta):
				_enter(State.LATCH, tuning.latch_time)
				events.append(&"hook")
		State.LATCH:
			if _count_down(delta):
				_on_wall = false
				_enter(State.CHARGE, 0.0)
				events.append(&"charge")
		State.CHARGE:
			_charge(delta, player, player_dashing, events)
		State.STUNNED:
			if _count_down(delta):
				_return(player.x)
		State.RETURN:
			if _count_down(delta):
				_cling(events)
		State.ROAR:
			if _count_down(delta):
				if phase == 3:
					_from = _pos
					_on_wall = false
					_enter(State.DROP, tuning.drop_time)
				elif _on_wall:
					_cling(events)
				else:
					_return(player.x)
		State.DROP:
			if _count_down(delta):
				_enter(State.STALK, 0.0)
				events.append(&"landed")
		State.STALK:
			_stalk(delta, player, player_on_floor, events)
		State.LUNGE_WINDUP:
			if _count_down(delta):
				_from = _pos
				_enter(State.LUNGE, tuning.lunge_time)
				events.append(&"lunge")
		State.RISING_WINDUP:
			if _count_down(delta):
				_enter(State.RISING, tuning.rising_time)
				events.append(&"rising")
		State.LUNGE, State.RISING:
			if _count_down(delta):
				_enter(State.RECOVER, tuning.recover_time)
		State.RECOVER:
			if _count_down(delta):
				_enter(State.STALK, 0.0)
		State.DEFEATED:
			_count_down(delta)
	if _roar_pending and state not in UNSETTLED:
		_roar(events)
	_place()
	return events


## True while he swings across the arena: leaping off his wall, ring to ring, and onto the other wall.
func is_swinging() -> bool:
	return state == State.SWING


## True while his swing can strike Hopmaru: swinging, and not flinching from a hit that landed on it.
func swing_hurts() -> bool:
	return is_swinging() and not _flinched


## True while his guard is up against every katana strike, so none of them can land; it drops for his openings.
func is_guarded() -> bool:
	if state in [State.WAITING, State.DEFEATED]:
		return false
	for kind in OPENING_HITS:
		if damage_scale(kind) > 0.0:
			return false
	return true


## True while a ring holds his rope (during a swing's arcs, not its leaps).
func is_on_rope() -> bool:
	return is_swinging() and _arc_at(_swing_elapsed()) >= 0


## The ring holding his rope, or Vector2.ZERO when none does.
func rope_anchor() -> Vector2:
	if not is_swinging():
		return Vector2.ZERO
	var arc := _arc_at(_swing_elapsed())
	return _travel_rings()[arc] if arc >= 0 else Vector2.ZERO


## True while his hook holds Hopmaru: the rope drawing taut, then the charge down it.
func is_hooking() -> bool:
	return state in [State.LATCH, State.CHARGE]


## True while he lies stunned after a dodged charge crashed him.
func is_stunned() -> bool:
	return state == State.STUNNED


## True while his ground lunge carries him forward, blade out.
func is_lunging() -> bool:
	return state == State.LUNGE


## True while his rising slash cuts the air above him.
func is_rising() -> bool:
	return state == State.RISING


## Multiplier for a hit of this kind (&"shuriken", &"slash", &"spin", &"dash_slash", &"spear_charge",
## &"dive_strike"): shuriken in phase one, jump and dash attacks mid-swing, while stunned in phase two and all through
## phase three.
func damage_scale(kind: StringName) -> float:
	if state in [State.WAITING, State.ROAR, State.DROP, State.DEFEATED]:
		return 0.0
	if state == State.SWING and kind in OPENING_HITS:
		return 1.0
	match phase:
		1:
			return 1.0 if kind == &"shuriken" else 0.0
		2:
			return 1.0 if state == State.STUNNED and kind in OPENING_HITS else 0.0
	return 1.0 if kind in OPENING_HITS else 0.0


## True when a katana hit of this kind clangs off his blade instead of landing: any blade hit that does no damage.
func clangs(kind: StringName) -> bool:
	if kind == &"shuriken" or state in [State.WAITING, State.DEFEATED]:
		return false
	return damage_scale(kind) == 0.0


## Tells the brain his health changed. Returns &"roar" when it starts a new phase, &"defeated" at 0, otherwise &"".
## A roar during a swing, charge, leap or lunge waits for it to finish.
func on_hp_changed(hp: int, maximum: int) -> StringName:
	if state == State.DEFEATED:
		return &""
	if state == State.SWING:
		_flinched = true
	if hp <= 0:
		_roar_pending = false
		_from = _pos
		_enter(State.DEFEATED, DEFEAT_FALL_TIME)
		return &"defeated"
	var next := _phase_for(hp, maximum)
	if next <= phase:
		return &""
	_next_phase = next
	if state in UNSETTLED:
		_roar_pending = true
		return &""
	_roar([])
	return &"roar"


func _phase_for(hp: int, maximum: int) -> int:
	if hp <= roundi(maximum * tuning.phase_three_at):
		return 3
	if hp <= roundi(maximum * tuning.phase_two_at):
		return 2
	return 1


## Tells and pauses shrink after phase one and with rage.
func _haste() -> float:
	var scale := tuning.phase_two_windup_scale if phase >= 2 else 1.0
	return scale * (1.0 - rage * tuning.rage_windup_per_run)


func _face(player_x: float) -> void:
	var dx := player_x - _pos.x
	if absf(dx) > 4.0:
		facing = signf(dx)


func _cling(events: Array[StringName]) -> void:
	_on_wall = true
	_enter(State.CLING, tuning.cling_time * _haste())
	events.append(&"cling")


func _wind_up_fan(events: Array[StringName]) -> void:
	_enter(State.FAN_WINDUP, windup(tuning.fan_windup))
	events.append(&"fan_mark")


## The wave's stars fly out from him, the middle one straight at Hopmaru and the rest fanned evenly around it.
func _throw_fan(player: Vector2) -> void:
	var count := tuning.small_fan_count if _wave == 0 else tuning.big_fan_count
	var speed := tuning.small_fan_speed if _wave == 0 else tuning.big_fan_speed
	var aim := (player - _pos).normalized()
	if aim == Vector2.ZERO:
		aim = Vector2(facing, 0.0)
	fan = []
	var half := (count - 1) / 2.0
	for i in count:
		fan.append(aim.rotated(deg_to_rad((i - half) * tuning.fan_spread_degrees)) * speed)


## Straight down the rope at Hopmaru. On reaching him, a dash crashes him; otherwise the charge lands.
func _charge(delta: float, player: Vector2, player_dashing: bool, events: Array[StringName]) -> void:
	var to := player - _pos
	_pos += to.limit_length(tuning.charge_speed * delta)
	if _pos.distance_to(player) > tuning.contact_reach:
		return
	if player_dashing:
		_pos.x = clampf(_pos.x, _left + HALF.x, _right - HALF.x)
		_from = _pos
		_enter(State.STUNNED, tuning.stun_time)
		events.append(&"crash")
	else:
		events.append(&"charge_hit")
		_return(player.x)


## A leap back up to the wall farther from Hopmaru.
func _return(player_x: float) -> void:
	_side = -1.0 if player_x > (_left + _right) / 2.0 else 1.0
	_from = _pos
	_arc = tuning.return_height
	_on_wall = false
	_enter(State.RETURN, tuning.return_time)


## On the floor: a rising slash at a jump from close by, a small wave at Hopmaru standing up on a ledge out of reach, a
## lunge when he is near, otherwise a walk toward him.
func _stalk(delta: float, player: Vector2, player_on_floor: bool, events: Array[StringName]) -> void:
	_face(player.x)
	var to := player - _pos
	var reach := tuning.anti_air_reach
	if not player_on_floor and absf(to.x) <= reach.x and to.y < 0.0 and -to.y <= reach.y:
		_enter(State.RISING_WINDUP, windup(tuning.rising_windup))
		events.append(&"rising_mark")
	elif player_on_floor and -to.y > tuning.ledge_rise:
		_wave = 0
		_wind_up_fan(events)
	elif absf(to.x) <= tuning.lunge_range:
		_enter(State.LUNGE_WINDUP, windup(tuning.lunge_windup))
		events.append(&"lunge_mark")
	else:
		_pos.x = clampf(move_toward(_pos.x, player.x, tuning.stalk_speed * delta), _left + HALF.x, _right - HALF.x)


func _roar(events: Array[StringName]) -> void:
	_roar_pending = false
	phase = _next_phase
	_enter(State.ROAR, tuning.roar_time)
	events.append(&"roar")


## Where he is this frame: on his wall, along a swing or leap, falling to the floor, or along a lunge.
func _place() -> void:
	match state:
		State.WAITING, State.CLING, State.FAN_WINDUP, State.WAVE_PAUSE, State.HOOK_WINDUP, State.LATCH:
			if _on_wall:
				_pos = _wall_point(_side)
		State.SWING:
			_pos = _swing_point(_swing_elapsed())
		State.RETURN:
			var t := clampf(1.0 - _timer / tuning.return_time, 0.0, 1.0)
			_pos = _from.lerp(_wall_point(_side), t) + Vector2(0.0, -4.0 * _arc * t * (1.0 - t))
		State.STUNNED:
			_pos = _fall((tuning.stun_time - _timer) / tuning.drop_time)
		State.DROP:
			_pos = _fall(1.0 - _timer / tuning.drop_time)
		State.DEFEATED:
			_pos = _fall(1.0 - _timer / DEFEAT_FALL_TIME)
		State.LUNGE:
			var t := clampf(1.0 - _timer / tuning.lunge_time, 0.0, 1.0)
			_pos.x = clampf(_from.x + facing * tuning.lunge_distance * t, _left + HALF.x, _right - HALF.x)


## Where he clings to a wall: 1.0 the right one, -1.0 the left one.
func _wall_point(side: float) -> Vector2:
	return Vector2(_right - HALF.x if side > 0.0 else _left + HALF.x, _cling_y)


## A whole swing: a leap off his wall, one arc under each ring, and a leap onto the other wall.
func _swing_time() -> float:
	return 2.0 * tuning.swing_leap_time + _rings.size() * tuning.swing_arc_time


func _swing_elapsed() -> float:
	return clampf(_swing_time() - _timer, 0.0, _swing_time())


## The rings in the order he swings through them, from the wall he set off from.
func _travel_rings() -> Array[Vector2]:
	var rings := _rings.duplicate()
	if _side > 0.0:
		rings.reverse()
	return rings


## The arc (index into _travel_rings) he is on `elapsed` seconds into the swing, or -1 while he leaps.
func _arc_at(elapsed: float) -> int:
	var on_rings := elapsed - tuning.swing_leap_time
	if on_rings < 0.0 or on_rings >= _rings.size() * tuning.swing_arc_time:
		return -1
	return mini(int(on_rings / tuning.swing_arc_time), _rings.size() - 1)


## Where he is `elapsed` seconds into a swing. Each arc runs under its ring at a rope's length (the ring down to his
## clinging height), from halfway back to the ring before it to halfway on to the next, so the arcs meet; it is a
## little faster at the bottom, as a pendulum is. The leaps hop between those ends and the walls.
func _swing_point(elapsed: float) -> Vector2:
	var rings := _travel_rings()
	var arc := _arc_at(elapsed)
	if arc < 0:
		var leaving := elapsed < tuning.swing_leap_time
		var landing_from := tuning.swing_leap_time + rings.size() * tuning.swing_arc_time
		var t := clampf((elapsed if leaving else elapsed - landing_from) / tuning.swing_leap_time, 0.0, 1.0)
		var from := _wall_point(_side) if leaving else _arc_end(rings, rings.size() - 1, 1.0)
		var to := _arc_end(rings, 0, -1.0) if leaving else _wall_point(-_side)
		return from.lerp(to, t) + Vector2(0.0, -4.0 * tuning.swing_leap_height * t * (1.0 - t))
	var u := (elapsed - tuning.swing_leap_time - arc * tuning.swing_arc_time) / tuning.swing_arc_time
	var s := u - 0.3 * sin(TAU * u) / TAU
	var ring := rings[arc]
	var start := _arc_end(rings, arc, -1.0)
	var end := _arc_end(rings, arc, 1.0)
	var angle := lerpf(atan2(start.x - ring.x, start.y - ring.y), atan2(end.x - ring.x, end.y - ring.y), s)
	return ring + (_cling_y - ring.y) * Vector2(sin(angle), cos(angle))


## One end of the arc under rings[index]: its start (end -1.0) or its finish (end 1.0), on the rope, halfway to the
## neighbouring ring on that side (the first and last arcs reach as far out as they do inward).
func _arc_end(rings: Array[Vector2], index: int, end: float) -> Vector2:
	var ring := rings[index]
	var rope := _cling_y - ring.y
	var neighbour := index + int(end)
	if neighbour < 0 or neighbour >= rings.size():
		neighbour = index - int(end)
	var half := rope * 0.85
	if neighbour >= 0 and neighbour < rings.size():
		half = minf(absf(rings[neighbour].x - ring.x) / 2.0, rope * 0.95)
	return ring + Vector2(-_side * end * half, sqrt(rope * rope - half * half))


## A drop from where he set off straight down to the floor, t (0..1) of the way.
func _fall(t: float) -> Vector2:
	t = clampf(t, 0.0, 1.0)
	return Vector2(_from.x, lerpf(_from.y, _floor - HALF.y, t * t))


## Counts the state timer down; true once it runs out.
func _count_down(delta: float) -> bool:
	_timer -= delta
	return _timer <= 0.0


func _enter(next: State, seconds: float) -> void:
	state = next
	_timer = seconds
