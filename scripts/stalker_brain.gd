# ABOUTME: Pure fight logic for Tsukikage the Roof Stalker: he perches on moving roofs and strikes the street (dive, tile
# ABOUTME: rain, shuriken fan, chain sweep), slashes anyone on his roof, hops between roofs, roars into phase two at half.
class_name StalkerBrain
extends RefCounted

enum State { WAITING, PERCH, WINDUP, DIVE, GROUNDED, LEAP_UP, HOP, ATTACK, RECOVER, ROAR, DEFEATED }
enum Move { DIVE, TILES, FAN, CHAIN, ROOF_SLASH }

## His moves from a roof, in the order he uses them.
const ROTATION: Array[Move] = [Move.DIVE, Move.TILES, Move.FAN, Move.CHAIN]
const PHASE_TWO_AT := Boss.PHASE_TWO_AT
## Seconds the beaten boss takes to drop to the street.
const DEFEAT_FALL_TIME := 0.5
## Seconds he stays in the attack pose after throwing the fan or calling the tiles.
const THROW_TIME := 0.2

var tuning: StalkerTuning
## Lost runs against this boss, capped at tuning.max_rage.
var rage: int
var state: State = State.WAITING
var move: Move = Move.DIVE
## 1.0 facing right, -1.0 facing left.
var facing: float = -1.0
var phase: int = 1
## The arena's inner walls and the street's top.
var arena_left: float = -INF
var arena_right: float = INF
var street_y: float = 0.0
## The roof he stands on (or is hopping to), an index into the roofs passed to tick.
var roof: int = 0
## Where the current dive lands (the red mark).
var target_x: float = 0.0
## Where the current wave of tiles lands, and where the fan's stars come down.
var tiles: Array[float] = []
var fan: Array[float] = []

var _timer: float = 0.0
var _next: int = 0
var _pos: Vector2 = Vector2.ZERO
## Where a dive, hop or leap set off from, and the arc's height above the straight line between its ends.
var _from: Vector2 = Vector2.ZERO
var _arc: float = 0.0
var _on_street: bool = false
var _roar_pending: bool = false
## Phase two: the second dive of a pair is still to come, or is the one under way.
var _pair_left: bool = false
var _second_dive: bool = false
var _second_wave_left: float = -1.0


func _init(boss_tuning: StalkerTuning, lost_runs: int = 0) -> void:
	tuning = boss_tuning
	rage = clampi(lost_runs, 0, tuning.max_rage)


func max_hp() -> int:
	return roundi(tuning.max_hp * (1.0 + rage * tuning.rage_hp_per_run))


## Seconds of telegraph before a move, shorter in phase two and with rage.
func windup_time(which: Move) -> float:
	var base: float = [tuning.dive_windup, tuning.tiles_windup, tuning.fan_windup, tuning.chain_windup,
		tuning.roof_slash_windup][which]
	return base * _haste()


## Seconds a tile's shadow shows before it lands: the tile rain's wind-up.
func tile_warning() -> float:
	return windup_time(Move.TILES)


## The fight begins: he crouches on his roof, sizing Hopmaru up.
func start() -> void:
	if state == State.WAITING:
		_enter(State.PERCH, tuning.perch_time * _haste())


## His feet, in world space.
func position() -> Vector2:
	return _pos


## Advances the fight. roofs are the roofs' top-center points this frame, player is Hopmaru's feet, and player_roof
## the roof he stands on (-1 for none). Returns what happened: &"dive_mark", &"dive", &"land", &"tile_marks", &"fan",
## &"chain", &"roof_slash", &"hop", &"roar".
func tick(delta: float, roofs: Array[Vector2], player: Vector2, player_roof: int) -> Array[StringName]:
	var events: Array[StringName] = []
	match state:
		State.WAITING:
			pass
		State.PERCH:
			_face(player.x)
			if player_roof == roof:
				_wind_up(Move.ROOF_SLASH, player.x, events)
			elif _count_down(delta):
				_wind_up(ROTATION[_next], player.x, events)
				_next = (_next + 1) % ROTATION.size()
		State.WINDUP:
			_face(player.x)
			if _count_down(delta):
				_unleash(roofs, player.x, events)
		State.DIVE:
			if _count_down(delta):
				_land(events)
		State.GROUNDED:
			if _count_down(delta):
				if _pair_left:
					_pair_left = false
					_wind_up(Move.DIVE, player.x, events)
				else:
					_leave_street(roofs, player_roof)
		State.LEAP_UP, State.HOP:
			if _count_down(delta):
				_enter(State.PERCH, tuning.perch_time * _haste())
				if _roar_pending:
					_roar(events)
		State.ATTACK:
			if _second_wave_left >= 0.0:
				_second_wave_left -= delta
				if _second_wave_left < 0.0:
					tiles = _second_wave(tiles)
					events.append(&"tile_marks")
			if _count_down(delta):
				_enter(State.RECOVER, tuning.recover_time)
		State.RECOVER:
			if _count_down(delta):
				_hop(roofs, player_roof, events)
		State.ROAR:
			if _count_down(delta):
				if _on_street:
					_leave_street(roofs, player_roof)
				else:
					_enter(State.PERCH, tuning.perch_time * _haste())
		State.DEFEATED:
			_count_down(delta)
	_place(roofs)
	return events


## Seconds until the current state ends.
func time_left() -> float:
	return maxf(_timer, 0.0)


## The sweeping chain's front, as a world x, while the chain sweep is on: from the wall behind him to the far wall.
func chain_front() -> float:
	var t := clampf(1.0 - _timer / tuning.chain_time, 0.0, 1.0)
	var start := arena_left if facing > 0.0 else arena_right
	var end := arena_right if facing > 0.0 else arena_left
	return lerpf(start, end, t)


## True while the chain is sweeping the street.
func is_chain_sweeping() -> bool:
	return state == State.ATTACK and move == Move.CHAIN


## True while his roof slash cuts across his roof.
func is_roof_slashing() -> bool:
	return state == State.ATTACK and move == Move.ROOF_SLASH


## Multiplier for a hit: 0 while he can't be hurt, otherwise full from any side.
func damage_scale() -> float:
	match state:
		State.WAITING, State.ROAR, State.DEFEATED:
			return 0.0
	return 1.0


## Tells the brain his health changed. Returns &"roar" when it starts phase two, &"defeated" at 0, otherwise &"".
## A roar while he is in the air waits for him to land.
func on_hp_changed(hp: int, maximum: int) -> StringName:
	if state == State.DEFEATED:
		return &""
	if hp <= 0:
		_from = _pos
		_enter(State.DEFEATED, DEFEAT_FALL_TIME)
		return &"defeated"
	if phase == 1 and not _roar_pending and hp <= maximum * PHASE_TWO_AT:
		if state in [State.DIVE, State.HOP, State.LEAP_UP]:
			_roar_pending = true
			return &""
		_roar([])
		return &"roar"
	return &""


## Wind-ups (and the pause before each move) shrink in phase two and with rage.
func _haste() -> float:
	var scale := tuning.phase_two_windup_scale if phase == 2 else 1.0
	return scale * (1.0 - rage * tuning.rage_windup_per_run)


func _face(player_x: float) -> void:
	var dx := player_x - _pos.x
	if absf(dx) > 4.0:
		facing = signf(dx)


func _wind_up(which: Move, player_x: float, events: Array[StringName]) -> void:
	move = which
	_enter(State.WINDUP, windup_time(which))
	match which:
		Move.DIVE:
			target_x = clampf(player_x, arena_left + tuning.dive_burst_reach, arena_right - tuning.dive_burst_reach)
			events.append(&"dive_mark")
		Move.TILES:
			tiles = _tile_spots(player_x)
			events.append(&"tile_marks")


func _unleash(roofs: Array[Vector2], player_x: float, events: Array[StringName]) -> void:
	match move:
		Move.DIVE:
			_from = _pos
			_second_dive = _on_street
			_arc = tuning.pair_leap_height if _second_dive else 0.0
			_on_street = false
			_enter(State.DIVE, tuning.dive_time)
			events.append(&"dive")
		Move.TILES:
			_enter(State.ATTACK, THROW_TIME)
			if phase == 2:
				_timer = tuning.second_wave_delay + THROW_TIME
				_second_wave_left = tuning.second_wave_delay
		Move.FAN:
			fan = []
			var half := (tuning.fan_count - 1) / 2.0
			for i in tuning.fan_count:
				fan.append(player_x + (i - half) * tuning.fan_spacing)
			_enter(State.ATTACK, THROW_TIME)
			events.append(&"fan")
		Move.CHAIN:
			_enter(State.ATTACK, tuning.chain_time)
			events.append(&"chain")
		Move.ROOF_SLASH:
			_enter(State.ATTACK, tuning.roof_slash_time)
			events.append(&"roof_slash")


func _land(events: Array[StringName]) -> void:
	_on_street = true
	_pos = Vector2(target_x, street_y)
	events.append(&"land")
	var first_of_pair := phase == 2 and not _second_dive
	_pair_left = first_of_pair
	_enter(State.GROUNDED, tuning.pair_pause if first_of_pair else tuning.grounded_time)
	if _roar_pending:
		_pair_left = false
		_roar(events)


## From the street back up to the roof nearest him that Hopmaru isn't standing on.
func _leave_street(roofs: Array[Vector2], player_roof: int) -> void:
	var best := -1
	for i in roofs.size():
		if i == player_roof:
			continue
		if best < 0 or absf(roofs[i].x - _pos.x) < absf(roofs[best].x - _pos.x):
			best = i
	roof = best
	_from = _pos
	_arc = tuning.leap_up_height
	_on_street = false
	_enter(State.LEAP_UP, tuning.leap_up_time)


## To the next roof along (skipping the one Hopmaru stands on).
func _hop(roofs: Array[Vector2], player_roof: int, events: Array[StringName]) -> void:
	var next := (roof + 1) % roofs.size()
	if next == player_roof:
		next = (next + 1) % roofs.size()
	roof = next
	_from = _pos
	_arc = tuning.hop_height
	_enter(State.HOP, tuning.hop_time)
	events.append(&"hop")


## tile_count spots tile_spacing apart, one right under Hopmaru, the rest the nearest that fit inside the arena.
func _tile_spots(player_x: float) -> Array[float]:
	var low := arena_left + tuning.tile_margin
	var high := arena_right - tuning.tile_margin
	var centre := clampf(player_x, low, high)
	var candidates: Array[float] = []
	var reach := ceili((high - low) / tuning.tile_spacing)
	for k in range(-reach, reach + 1):
		var x := centre + k * tuning.tile_spacing
		if x >= low and x <= high:
			candidates.append(x)
	candidates.sort_custom(func(a: float, b: float) -> bool: return absf(a - centre) < absf(b - centre))
	var spots: Array[float] = candidates.slice(0, tuning.tile_count)
	spots.sort()
	return spots


## The second wave lands in the first wave's gaps: halfway between neighbouring spots.
func _second_wave(first: Array[float]) -> Array[float]:
	var spots: Array[float] = []
	for i in range(1, first.size()):
		spots.append((first[i - 1] + first[i]) / 2.0)
	return spots


func _roar(events: Array[StringName]) -> void:
	_roar_pending = false
	phase = 2
	_enter(State.ROAR, tuning.roar_time)
	events.append(&"roar")


## Where his feet are this frame: riding his roof, on the street, or along a dive, hop or leap.
func _place(roofs: Array[Vector2]) -> void:
	match state:
		State.WAITING, State.PERCH:
			_pos = roofs[roof]
		State.WINDUP, State.ATTACK, State.RECOVER, State.ROAR:
			if not _on_street:
				_pos = roofs[roof]
		State.DIVE:
			_pos = _along(_from, Vector2(target_x, street_y), 1.0 - _timer / tuning.dive_time)
		State.LEAP_UP:
			_pos = _along(_from, roofs[roof], 1.0 - _timer / tuning.leap_up_time)
		State.HOP:
			_pos = _along(_from, roofs[roof], 1.0 - _timer / tuning.hop_time)
		State.DEFEATED:
			var t := clampf(1.0 - _timer / DEFEAT_FALL_TIME, 0.0, 1.0)
			_pos = Vector2(_from.x, lerpf(_from.y, street_y, t * t))


## A point t (0..1) of the way from `from` to `to`, lifted by the current arc.
func _along(from: Vector2, to: Vector2, t: float) -> Vector2:
	t = clampf(t, 0.0, 1.0)
	return from.lerp(to, t) + Vector2(0.0, -4.0 * _arc * t * (1.0 - t))


## Counts the state timer down; true once it runs out.
func _count_down(delta: float) -> bool:
	_timer -= delta
	return _timer <= 0.0


func _enter(next: State, seconds: float) -> void:
	state = next
	_timer = seconds
