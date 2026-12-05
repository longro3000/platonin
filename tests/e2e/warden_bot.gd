# ABOUTME: Boss fight brain for the e2e RouteBot: reads the boss's state and answers each move the way a player would
# ABOUTME: (jump the charge and the sweep, punish the stun, run from the slam, jump shockwaves, keep away in between).
extends RefCounted

## Jump the charge once its front is this close to Hopmaru's center (the jump clears its 56px height after ~0.1s).
const CHARGE_JUMP_GAP := 90.0
## How far in front of his center the charge hitbox reaches.
const CHARGE_FRONT := 48.0
## Before a charge, leave this much room between Hopmaru and the wall behind him: in phase two the charge bounces
## off that wall and comes back, and Hopmaru must have landed from the first jump by then.
const CHARGE_ROOM := 260.0
## ...but stay at least this far from him, so the jump can be timed.
const CHARGE_MIN_DIST := 160.0
## Watch shockwaves rolling at Hopmaru from this far, and jump one once it is this close.
const WAVE_WATCH := 220.0
const WAVE_JUMP_GAP := 56.0
## Jump a sweep this many seconds before his wind-up ends; the sweep is low, at his feet.
const SWEEP_JUMP_LEAD := 0.1
## Distance the bot keeps from him between moves, so he picks a far move (charge or slam) over a sweep.
const KEEP_AWAY := 300.0
## Never back into a wall closer than this.
const WALL_ROOM := 40.0
## Stand this far from his center to slash him: past his body, inside the katana's reach.
const SLASH_NEAR := 34.0
const SLASH_FAR := 52.0
## Run this far from where a slam lands.
const SLAM_CLEAR := 150.0
## Stop slashing and step back this many seconds before his stun wears off, so his body doesn't catch Hopmaru.
const STUN_LEAVE_EARLY := 0.35

var level: Level
## Frames the boss has spent in his current state, and that state.
var _state_frames := 0
var _state: int = -1
## The way the current charge set off, to notice a bounce off the wall (phase two).
var _charge_dir := 0.0


func _init(on_level: Level) -> void:
	level = on_level


## True while the fight is on: the arena has started and the boss is not yet beaten.
func fighting() -> bool:
	var arena := level.boss_arena
	return arena != null and arena.has_started() and not arena.is_cleared() and is_instance_valid(arena.boss())


## What to press this frame: {"move": -1/0/1, "jump": bool, "slash": bool}. Call once per physics frame.
func decide() -> Dictionary:
	var boss := level.boss_arena.boss() as GateWarden
	var player := level.player
	_count_state(boss.brain.state)
	if not player.controls_enabled:
		return _press(0)
	var dx := boss.global_position.x - player.global_position.x
	var toward := 1 if dx >= 0.0 else -1
	var dist := absf(dx)
	var wave := _incoming_wave()
	if wave:
		# Stand and jump it as it arrives; in the air drift against it, so it passes under quickly.
		var gap := absf(player.global_position.x - wave.global_position.x)
		if player.is_on_floor():
			return _press(0, gap < WAVE_JUMP_GAP)
		return _press(-int(wave.direction))
	match boss.brain.state:
		WardenBrain.State.STUNNED:
			if _seconds_in_state() > boss.warden_tuning.stun_time - STUN_LEAVE_EARLY:
				return _press(_away(toward))
			return _punish(dist, toward, player)
		WardenBrain.State.CHARGE:
			var heading := signf(boss.brain.speed_x())
			if _state_frames == 1:
				_charge_dir = heading
			var coming := heading == -float(toward)
			if coming and dist - CHARGE_FRONT < CHARGE_JUMP_GAP and player.is_on_floor():
				return _press(toward, true)
			if coming:
				return _press(toward if not player.is_on_floor() else 0)
			# Past him. In phase two his first crash bounces him back, so hang back and jump him again; otherwise
			# follow him to the wall he crashes into.
			var bounce_due := boss.brain.phase == 2 and heading == _charge_dir
			return _press(_away(toward) if bounce_due else toward)
		WardenBrain.State.LEAP:
			return _flee_from(boss.leap_target_x())
		WardenBrain.State.WINDUP:
			if boss.brain.move == WardenBrain.Move.SWEEP:
				var left := boss.brain.windup_time(WardenBrain.Move.SWEEP) - _seconds_in_state()
				return _press(0, left <= SWEEP_JUMP_LEAD and player.is_on_floor())
			if boss.brain.move == WardenBrain.Move.SLAM:
				return _press(0)
			if boss.brain.move == WardenBrain.Move.CHARGE and _room_on(-toward) < CHARGE_ROOM and dist > CHARGE_MIN_DIST:
				return _press(toward)
			return _press(0)
		WardenBrain.State.SWEEP:
			return _press(0, player.is_on_floor() and dist < boss.warden_tuning.sweep_reach + 20.0)
	if dist < KEEP_AWAY:
		return _press(_away(toward))
	return _press(0)


## Close in on the stunned boss and slash, facing him.
func _punish(dist: float, toward: int, player: Player) -> Dictionary:
	if dist > SLASH_FAR:
		return _press(toward)
	if dist < SLASH_NEAR:
		return _press(-toward)
	if player.facing() != float(toward):
		return _press(toward)
	return _press(0, false, true)


## Step away from him, unless a wall is right behind Hopmaru.
func _away(toward: int) -> int:
	return -toward if _room_on(-toward) > WALL_ROOM else 0


## Runs away from where a slam lands until clear of it, toward the side with room (under him if need be).
func _flee_from(x: float) -> Dictionary:
	var px := level.player.global_position.x
	if absf(px - x) >= SLAM_CLEAR:
		return _press(0)
	var away := 1 if px >= x else -1
	if _room_on(away) < SLAM_CLEAR - absf(px - x):
		away = -away
	return _press(away)


## Space between Hopmaru and the arena wall on the given side (1 right, -1 left).
func _room_on(side: int) -> float:
	var arena := level.boss_arena
	var px := level.player.global_position.x
	if side < 0:
		return px - arena.entry_gate().world_rect().end.x
	return arena.exit_gate().world_rect().position.x - px


## The nearest shockwave rolling at Hopmaru within WAVE_WATCH, or null.
func _incoming_wave() -> Shockwave:
	var px := level.player.global_position.x
	var nearest: Shockwave = null
	for node in level.get_tree().get_nodes_in_group("shockwaves"):
		var wave := node as Shockwave
		var gap := px - wave.global_position.x
		if signf(gap) == wave.direction and absf(gap) < WAVE_WATCH:
			if nearest == null or absf(gap) < absf(px - nearest.global_position.x):
				nearest = wave
	return nearest


func _count_state(state: int) -> void:
	if state != _state:
		_state = state
		_state_frames = 0
	_state_frames += 1


func _seconds_in_state() -> float:
	return float(_state_frames) / Engine.physics_ticks_per_second


func _press(move: int, jump: bool = false, slash: bool = false) -> Dictionary:
	return {"move": move, "jump": jump, "slash": slash}
