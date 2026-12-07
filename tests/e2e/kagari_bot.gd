# ABOUTME: Kagari fight brain for the e2e RouteBot: in phase 1 throws shuriken as his swing dips to the floor, dashing
# ABOUTME: through his waves; phase 2 dashes as his hook charge arrives and spins on him; phase 3 dashes his lunge.
extends RefCounted

const SPOT_SLACK := 6.0
## Dash through a star once it is this close and still coming.
const STAR_DASH_RANGE := 90.0
## Sidestepping stars: Hopmaru's half-width and height, a star's half-width, the room left around its path, how far each
## side to look for a clear spot and in what steps, how far ahead a step is checked, and the room kept from the walls.
const PLAYER_HALF := 16.0
const PLAYER_HEIGHT := 32.0
const STAR_HALF := 7.0
const STAR_MARGIN := 6.0
const SEARCH := 300.0
const SEARCH_STEP := 6.0
const STEP_AHEAD := 24.0
const WALL_ROOM := 30.0
## How far a ground dash carries him, roughly.
const DASH_LENGTH := 110.0
## Dash as the hook charge comes within this far of Hopmaru.
const CHARGE_DASH_RANGE := 90.0
## Spin on him from within this far sideways; jump this many frames before slashing.
const SPIN_REACH := 30.0
const SPIN_AFTER_FRAMES := 5
## Stay this far from a wall on the floor in phase two, so his charge comes in from across the clearing.
const WAIT_FROM_WALL := 260.0
## Phase one: wait on this side of the middle, this far out (clear of the swing's low arc), and throw at the swing.
const HOME := 1.0
const SWING_SAFE := 240.0
const FRAME := 1.0 / 60.0
## Dash through his lunge this close to its wind-up's end.
const LUNGE_DASH_LEAD := 0.06

var level: Level
var _side: float = 1.0
var _spin_in: int = -1


func _init(on_level: Level) -> void:
	level = on_level


## True while the fight is on: the arena has started and the boss is not yet beaten.
func fighting() -> bool:
	var arena := level.boss_arena
	return arena != null and arena.has_started() and not arena.is_cleared() and is_instance_valid(arena.boss())


## What to press this frame: {"move", "jump", "slash", "dash", "throw"}. Call once per physics frame.
func decide() -> Dictionary:
	var boss := level.boss_arena.boss() as CanopyHook
	var brain := boss.brain
	var player := level.player
	if not player.controls_enabled:
		return _press(0)
	if _spin_in >= 0:
		_spin_in -= 1
		if _spin_in < 0:
			return _press(0, false, true)
		return _press(0)
	if brain.state in [KagariBrain.State.CLING, KagariBrain.State.FAN_WINDUP, KagariBrain.State.WAVE_PAUSE,
			KagariBrain.State.HOOK_WINDUP, KagariBrain.State.LATCH]:
		_side = signf(boss.global_position.x - _middle())
	if player.is_dashing():
		return _press(0)  # steering the other way would cut the dash short
	var star := _star_coming(player)
	if star and player.is_on_floor():
		return _dodge(star, player)
	match brain.phase:
		1:
			return _phase_one(brain, player)
		2:
			return _phase_two(boss, brain, player)
	return _phase_three(boss, brain, player)


## On the floor just outside the swing's low arc, facing the middle: his swing brings him down to Hopmaru's height, so
## throw as he sweeps past. Between swings, his waves are dodged (see decide).
func _phase_one(brain: KagariBrain, player: Player) -> Dictionary:
	var px := player.global_position.x
	if not player.is_on_floor():
		return _press(0)
	if _stars_cross(px):
		return _press(_toward(_safe_spot(px), px))
	var spot := _middle() + HOME * SWING_SAFE
	if absf(px - spot) > SPOT_SLACK:
		var dir := _toward(spot, px)
		return _press(0 if _stars_cross(px + dir * STEP_AHEAD) else dir)
	var facing_middle := -int(HOME)
	if player.facing() != float(facing_middle):
		return _press(facing_middle)
	return _press(0, false, false, false, brain.is_swinging() and _star_meets_him_at_the_bottom(brain, player))


## True on the frame a shuriken thrown now reaches the middle just as his swing bottoms out there: the star's flight
## (from Hopmaru's hand, a frame after the press) matches the swing's time left to its midpoint.
func _star_meets_him_at_the_bottom(brain: KagariBrain, player: Player) -> bool:
	var hand_x := player.global_position.x + player.facing() * Player.THROW_OFFSET.x
	var flight := absf(hand_x - _middle()) / player.combat.shuriken_speed + FRAME
	var to_bottom := brain.time_left() - brain.tuning.swing_time / 2.0
	return absf(to_bottom - flight) <= FRAME / 2.0


## On the floor, away from his wall, facing him: dash as the charge arrives, then spin on him while he is stunned.
func _phase_two(boss: CanopyHook, brain: KagariBrain, player: Player) -> Dictionary:
	var px := player.global_position.x
	var bx := boss.global_position.x
	if brain.is_stunned():
		return _punish(boss, player)
	if brain.state == KagariBrain.State.CHARGE:
		if boss.global_position.distance_to(player.global_position) < CHARGE_DASH_RANGE:
			return _press(0, false, false, true)
		return _press(0)
	if brain.is_hooking():
		return _press(0)
	if not player.is_on_floor():
		return _press(0)
	var wait_x := _wall_x(_side) - _side * WAIT_FROM_WALL
	if absf(px - wait_x) > SPOT_SLACK * 2.0:
		return _press(_toward(wait_x, px))
	var toward := 1 if bx > px else -1
	if player.facing() != float(toward):
		return _press(toward)
	return _press(0)


## He walks up and lunges: dash through the lunge, then jump slash him while he recovers.
func _phase_three(boss: CanopyHook, brain: KagariBrain, player: Player) -> Dictionary:
	var px := player.global_position.x
	var bx := boss.global_position.x
	var toward := 1 if bx > px else -1
	if brain.state == KagariBrain.State.LUNGE_WINDUP:
		if brain.time_left() <= LUNGE_DASH_LEAD:
			return _press(toward, false, false, true) if player.facing() == float(toward) else _press(toward)
		return _press(toward)
	if brain.state == KagariBrain.State.RECOVER and brain.time_left() > 0.5:
		return _punish(boss, player)
	if not player.is_on_floor():
		return _press(0)
	return _press(toward)


## Close in on him and jump slash (an air spin) from right beside him.
func _punish(boss: CanopyHook, player: Player) -> Dictionary:
	var dx := boss.global_position.x - player.global_position.x
	if not player.is_on_floor():
		return _press(0)
	if absf(dx) > SPIN_REACH:
		return _press(1 if dx > 0.0 else -1)
	_spin_in = SPIN_AFTER_FRAMES
	return _press(0, true)


## Through a star: turn to face it, then dash through it, unless that dash would run off the platform he stands on;
## then jump over it (a far-thrown star comes alone: its neighbours have fanned far apart by then).
func _dodge(star: ThrownStar, player: Player) -> Dictionary:
	var px := player.global_position.x
	var dir := 1 if star.global_position.x > px else -1
	var ground := player.standing_on() as Platform
	if player.is_on_floor() and ground:
		var rect := ground.world_rect()
		var after := px + dir * DASH_LENGTH
		if after < rect.position.x or after > rect.end.x:
			return _press(0, true)
	if player.facing() != float(dir):
		return _press(dir)
	return _press(0, false, false, true)


## Whether a star still in flight comes down through Hopmaru's height at x on the floor: its path's last
## PLAYER_HEIGHT pixels above its landing spot, widened by both half-widths and a margin.
func _stars_cross(x: float) -> bool:
	for node in level.get_tree().get_nodes_in_group("thrown_stars"):
		var star := node as ThrownStar
		if not star.monitoring:
			continue
		var to := star.landing_spot()
		var from := star.global_position
		var drop := to.y - from.y
		if drop <= 0.0:
			continue
		var slope := (to.x - from.x) / drop
		var high_x := to.x - slope * minf(PLAYER_HEIGHT, drop)
		var room := STAR_HALF + PLAYER_HALF + STAR_MARGIN
		if x > minf(to.x, high_x) - room and x < maxf(to.x, high_x) + room:
			return true
	return false


## The nearest x within SEARCH that no star comes down on, clear of the walls (Hopmaru's own x if none is).
func _safe_spot(px: float) -> float:
	for i in range(1, int(SEARCH / SEARCH_STEP) + 1):
		for side in [-1.0, 1.0]:
			var x: float = px + side * i * SEARCH_STEP
			if x < _arena_left() + WALL_ROOM or x > _arena_right() - WALL_ROOM:
				continue
			if not _stars_cross(x):
				return x
	return px


## A star in flight about to reach Hopmaru, or null.
func _star_coming(player: Player) -> ThrownStar:
	for node in level.get_tree().get_nodes_in_group("thrown_stars"):
		var star := node as ThrownStar
		if not star.monitoring:
			continue
		var to_player := player.global_position - star.global_position
		var heading := star.landing_spot() - star.global_position
		if to_player.length() < STAR_DASH_RANGE and heading.dot(to_player) > 0.0:
			return star
	return null


func _wall_x(side: float) -> float:
	return _arena_right() if side > 0.0 else _arena_left()


func _middle() -> float:
	return (_arena_left() + _arena_right()) / 2.0


func _toward(x: float, px: float) -> int:
	return 0 if absf(x - px) < 3.0 else (1 if x > px else -1)


func _arena_left() -> float:
	return level.boss_arena.entry_gate().world_rect().end.x


func _arena_right() -> float:
	return level.boss_arena.exit_gate().world_rect().position.x


func _press(move: int, jump: bool = false, slash: bool = false, dash: bool = false, throw: bool = false) -> Dictionary:
	return {"move": move, "jump": jump, "slash": slash, "dash": dash, "throw": throw}
