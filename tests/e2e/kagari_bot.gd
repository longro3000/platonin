# ABOUTME: Kagari fight brain for the e2e RouteBot: in phase 1 throws shuriken from the ledge by his wall, dashing his
# ABOUTME: waves and dropping to the floor under his swings; phase 2 dashes his hook charge and spins on him; phase 3 too.
extends RefCounted

const SPOT_SLACK := 6.0
## Dash through a star once it is this close and still coming.
const STAR_DASH_RANGE := 90.0
## How far a ground dash carries him, roughly.
const DASH_LENGTH := 110.0
## Dash as the hook charge comes within this far of Hopmaru.
const CHARGE_DASH_RANGE := 90.0
## Spin on him from within this far sideways; jump this many frames before slashing.
const SPIN_REACH := 30.0
const SPIN_AFTER_FRAMES := 5
## Stay this far from a wall on the floor in phase two, so his charge comes in from across the clearing.
const WAIT_FROM_WALL := 260.0
## Phase one: throw from a ledge between these distances from him (in shuriken range, with time to see his stars
## coming); jump up onto a ledge from this far out from its inner end.
const THROW_NEAREST := 120.0
const THROW_FARTHEST := 230.0
const CLIMB_RUN_UP := 80.0
## Dash through his lunge this close to its wind-up's end.
const LUNGE_DASH_LEAD := 0.06

var level: Level
var _side: float = 1.0
var _spin_in: int = -1
## The way a jump up onto a ledge is heading (0 when not climbing).
var _climb_dir: int = 0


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
	if brain.phase == 1 and _swing_coming(brain) and player.is_on_floor() and _on_a_ledge(player):
		return _dash_off_ledge(player)
	var star := _star_coming(player)
	if star and player.is_on_floor():
		return _dodge(star, player)
	match brain.phase:
		1:
			return _phase_one(boss, brain, player)
		2:
			return _phase_two(boss, brain, player)
	return _phase_three(boss, brain, player)


## Up on the ledge by his wall, in throwing range, facing him: throw while he clings (stars are dashed in decide).
## Once his big wave is out (his swing comes next), walk off the nearer end of the ledge to the floor, which his arcs
## never reach, and run to beside the ledge by the wall he swings to; once he clings there, jump onto it.
func _phase_one(boss: CanopyHook, brain: KagariBrain, player: Player) -> Dictionary:
	var px := player.global_position.x
	var standing := player.standing_on()
	var on_a_ledge := _on_a_ledge(player)
	if not player.is_on_floor():
		return _press(_climb_dir)
	_climb_dir = 0
	if _swing_coming(brain):
		var next_jump := _inner_end(_ledge(-_side), -_side) + _side * CLIMB_RUN_UP
		return _press(_toward(next_jump, px) if not on_a_ledge else 0)
	var ledge := _ledge(_side)
	var inner := _inner_end(ledge, _side)
	if standing != ledge:
		if on_a_ledge:
			return _press(_toward(_middle(), px))
		var jump_from := inner - _side * CLIMB_RUN_UP
		if absf(px - jump_from) > SPOT_SLACK:
			return _press(_toward(jump_from, px))
		_climb_dir = int(_side)
		return _press(_climb_dir, true)
	var away := absf(boss.global_position.x - px)
	if away > THROW_FARTHEST:
		return _press(int(_side))
	if away < THROW_NEAREST:
		return _press(-int(_side))
	if player.facing() != _side:
		return _press(int(_side))
	return _press(0, false, false, false, true)


func _on_a_ledge(player: Player) -> bool:
	var standing := player.standing_on()
	return standing is Platform and String(standing.name).begins_with("Ledge")


## Off the nearer end of the ledge Hopmaru stands on, in a dash (through any stars on the way): turn, then dash.
func _dash_off_ledge(player: Player) -> Dictionary:
	var px := player.global_position.x
	var rect := (player.standing_on() as Platform).world_rect()
	var out := -1 if px - rect.position.x < rect.end.x - px else 1
	if player.facing() != float(out):
		return _press(out)
	return _press(out, false, false, true)


## True from his big wave until his swing is over.
func _swing_coming(brain: KagariBrain) -> bool:
	return brain.is_swinging() or (brain.state == KagariBrain.State.WAVE_PAUSE
		and brain.fan.size() == brain.tuning.big_fan_count)


func _ledge(side: float) -> Platform:
	return level.get_node("LedgeRight" if side > 0.0 else "LedgeLeft")


## The ledge's end nearest the arena's middle.
func _inner_end(ledge: Platform, side: float) -> float:
	var rect := ledge.world_rect()
	return rect.position.x if side > 0.0 else rect.end.x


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
