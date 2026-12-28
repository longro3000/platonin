# ABOUTME: End-to-end test of 4-8's Hook loop with real presses: real Down + Hook strikes onto the guard across his reach,
# ABOUTME: then Up + Hook in the bounce, and jump then Up + Hook once landed (pad and keyboard timings), each swing to a ledge.
extends SceneTree

const LEVEL_PATH := "res://scenes/levels/level_4_8.tscn"
const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"dash", &"hook"]
## A plain held swing is let go at each of these angles past straight down, toward the ring's ledge.
const RELEASE_DEGREES := [15.0, 25.0, 30.0]
## The guard is placed every this many pixels across the floor he can reach (and at both ends of it); Hopmaru strikes
## from every standing spot on every ledge, this far apart.
const GUARD_STEP := 8.0
const LEDGE_STEP := 8.0
## Up + Hook during the bounce is pressed this many frames after the strike lands.
const BOUNCE_DELAYS := [1, 4, 8, 12]
## After landing, Up + Hook comes this many frames after the jump: pad style (jump, then stick up + Hook) from the frame
## after take-off, keyboard style (Up and jump together, then Hook) from the same frame. Both run past the jump's top.
const PAD_FIRST_FRAME := 1
const KEY_FIRST_FRAME := 0
const LAST_FRAME := 20
## From every landing spot, at least this many consecutive press frames must work for both styles.
const MIN_WINDOW := 10
## Landing spots closer together than this share one timing sweep (the one nearest each step and both ends are kept).
const LANDING_STEP := 4.0
## Every standing ledge must land at least this many real strikes in a sweep (the fewest, LedgeLeftLow's, is 10), so
## one wall's strikes can't quietly stop.
const MIN_STRIKES_PER_LEDGE := 8
## Frames a strike, a fall, a catch and a swing may each take before they have failed.
const STRIKE_FRAMES := 60
const FALL_FRAMES := 120
const CATCH_FRAMES := 20
const SWING_FRAMES := 300
## A hang guard: every attempt together takes about 1,045,000 frames.
const MAX_FRAMES := 1500000
## Hopmaru's feet are this far below his middle, and his body reaches this far either side of it.
const STANDING := 16.0
const HALF_WIDTH := 16.0

var _level: Level
var _player: Player
var _arena: BossArena
var _guard: SuperGuard
var _trials := 0
## With "survey" after "--", every failure is printed and the run goes on, to see them all at once.
var _survey := false
var _problems := 0
## Over every swing that lets go and lands on a ledge: the least margin it had (see _margin). And how many swings
## carried him onto a ledge before their release angle.
var _worst_clearance := INF
var _early_landings := 0


func _initialize() -> void:
	var progress: ProgressStore = root.get_node("Progress")
	progress.use_file("user://e2e_progress.cfg", true)
	for skill in [&"spear_charge", &"dive_strike", &"hook"]:
		progress.learn_skill(skill)
	_level = load(LEVEL_PATH).instantiate()
	_level.is_replay = true
	_survey = OS.get_cmdline_user_args().has("survey")
	root.add_child(_level)
	_run.call_deferred()


## A script error stops a coroutine without quitting, so a run that goes on too long fails.
func _physics_process(_delta: float) -> bool:
	if Engine.get_physics_frames() > MAX_FRAMES:
		_fail("still running after %d frames" % MAX_FRAMES)
	return false


func _run() -> void:
	await _frames(5)
	_player = _level.player
	_arena = _level.boss_arena
	_guard = _arena.boss() as SuperGuard
	_player.respawn_at(Vector2(_arena.trigger_x + 40.0, _level.spawn_point.global_position.y))
	await _frames(10)
	if not _player.controls_enabled:
		_fail("the fight never started")
		return
	# He stands where he is put, so every strike meets him there; Hopmaru takes no hits while trying.
	_guard.set_physics_process(false)
	_guard.health = Health.new(1000000)
	_player.unhurtable = true
	await _sweep("phase 1, every ledge standing", false)
	# Phase 2 comes at half his real health; then he is made unbeatable again for the sweep.
	_guard.health = Health.new(_guard.tuning.max_hp)
	var hurtbox: SuperGuardHurtbox = _guard.get_node("Hurtbox")
	while _guard.health.hp > _guard.health.max_hp / 2:
		hurtbox.take_hit(1, 1.0)
	_guard.health = Health.new(1000000)
	if _guard.brain.phase != 2:
		_fail("he never reached phase 2")
		return
	_guard.brain.state = SuperGuardBrain.State.WALK
	for ledge in _ledges():
		ledge.strike()
		ledge.strike()
	await _frames(int((CrackingLedge.SHAKE_TIME + 0.3) * 60.0))
	await _sweep("phase 2, only the never-breaking ledge standing", true)
	if _problems > 0:
		_fail("%d problems (survey)" % _problems)
		return
	print("E2E PASS: 4-8's Hook loop holds from every real strike (%d attempts in %d frames)" % [
		_trials, Engine.get_physics_frames()])
	quit(0)


## Strikes from every standing spot on every standing ledge onto the guard at every spot he can reach, then checks Up +
## Hook in the bounce from each strike and the jump then Up + Hook from where each strike lands him. With last_ledge,
## every swing must land on the never-breaking ledge.
func _sweep(label: String, last_ledge: bool) -> void:
	var standing := _standing_ledges()
	var top := standing[0] if last_ledge else null
	if last_ledge and (standing.size() != 1 or not top.unbreakable):
		_fail("%s: expected only the never-breaking ledge, found %s" % [label, standing.map(func(l): return l.name)])
		return
	_worst_clearance = INF
	_early_landings = 0
	var strikes: Array[Dictionary] = []
	for ledge in standing:
		var from_ledge := 0
		for spot in _standing_spots(ledge):
			for gx in _guard_xs():
				# Not every spot reaches every guard x: those strikes miss, and the count per ledge below is checked.
				var landing := await _landing_after_strike(spot, gx)
				if landing.is_empty():
					continue
				from_ledge += 1
				landing["spot"] = spot
				landing["gx"] = gx
				strikes.append(landing)
				for delay in BOUNCE_DELAYS:
					for release in RELEASE_DEGREES:
						var result := await _bounce_swing(spot, gx, delay, release)
						if not _lands(result, top) and _problem("%s: strike from %s onto the guard at x=%d, Up + Hook %d frames into the bounce, let go at %.0f deg: %s" % [
								label, spot, gx, delay, release, result]):
							return
		print("E2E %s: %d real strikes from %s" % [label, from_ledge, ledge.name])
		if from_ledge < MIN_STRIKES_PER_LEDGE and _problem("%s: only %d real strikes landed from %s (at least %d must)" % [
				label, from_ledge, ledge.name, MIN_STRIKES_PER_LEDGE]):
			return
	if strikes.is_empty():
		_fail("%s: no strike landed" % label)
		return
	print("E2E %s: %d real strikes, Up + Hook in the bounce lands on a ledge every time" % [label, strikes.size()])
	var worst_pad := 999
	var worst_key := 999
	for landing in _landing_samples(strikes):
		var pad := await _window(landing, false, top)
		var key := await _window(landing, true, top)
		print("E2E %s: landed at x=%.1f on %s: jump then Up + Hook works at pad frames %s, keyboard frames %s" % [
			label, landing["at"].x, landing["on"], _describe(pad), _describe(key)])
		var pad_frames := pad.y - pad.x + 1 if pad.y >= pad.x else 0
		var key_frames := key.y - key.x + 1 if key.y >= key.x else 0
		worst_pad = mini(worst_pad, pad_frames)
		worst_key = mini(worst_key, key_frames)
		if (pad_frames < MIN_WINDOW or key_frames < MIN_WINDOW) and _problem(
				"%s: from x=%.1f the jump then Up + Hook window is under %d frames (pad %s, keyboard %s)" % [
				label, landing["at"].x, MIN_WINDOW, _describe(pad), _describe(key)]):
			return
	print("E2E %s: narrowest jump then Up + Hook window: pad %d frames, keyboard %d frames" % [label, worst_pad, worst_key])
	print("E2E %s: the narrowest margin of any let-go swing over the ledges it came over is %.1f px; %d swings landed on a ledge before their release angle" % [
		label, _worst_clearance, _early_landings])


## The longest run of press frames from which the jump then Up + Hook lands on a ledge at every release angle, as
## (first, last); (0, -1) when none does.
func _window(landing: Dictionary, keyboard: bool, top: CrackingLedge) -> Vector2i:
	var best := Vector2i(0, -1)
	var run_start := -1
	for k in range(KEY_FIRST_FRAME if keyboard else PAD_FIRST_FRAME, LAST_FRAME + 1):
		var works := true
		for release in RELEASE_DEGREES:
			var result := await _landed_swing(landing["spot"], landing["gx"], k, keyboard, release)
			if not _lands(result, top):
				works = false
				if _survey:
					print("E2E SURVEY: from x=%.1f %s frame %d, let go at %.0f deg: %s" % [
						landing["at"].x, "keyboard" if keyboard else "pad", k, release, result])
				break
		if works:
			if run_start < 0:
				run_start = k
			if k - run_start > best.y - best.x:
				best = Vector2i(run_start, k)
		else:
			run_start = -1
	return best


func _describe(window: Vector2i) -> String:
	if window.y < window.x:
		return "none"
	return "%d-%d (%d)" % [window.x, window.y, window.y - window.x + 1]


func _lands(result: String, top: CrackingLedge) -> bool:
	if top:
		return result == top.name
	return result.begins_with("Ledge")


## The strikes whose landing spots get a timing sweep: the leftmost and rightmost landing on each wall's side, and the
## one nearest every LANDING_STEP between.
func _landing_samples(strikes: Array[Dictionary]) -> Array[Dictionary]:
	var picked: Array[Dictionary] = []
	for side in [-1, 1]:
		var middle := _floor().world_rect().get_center().x
		var group := strikes.filter(func(s): return signf(s["at"].x - middle) == side)
		if group.is_empty():
			continue
		group.sort_custom(func(a, b): return a["at"].x < b["at"].x)
		var next_x: float = group[0]["at"].x
		for i in group.size():
			var s: Dictionary = group[i]
			if s["at"].x >= next_x or i == group.size() - 1:
				picked.append(s)
				next_x = s["at"].x + LANDING_STEP
	return picked


## Strikes from spot onto the guard at gx with a real Down + Hook and waits for the bounce to land. Returns {"at": where
## he stands, "on": what on}, or {} when the Hook doesn't strike him there.
func _landing_after_strike(spot: Vector2, gx: float) -> Dictionary:
	if not await _strike(spot, gx):
		return {}
	for f in FALL_FRAMES:
		await _frames(1)
		if _player.is_on_floor():
			var on := _player.standing_on()
			return {"at": _player.global_position, "on": String(on.name) if on else "nothing"}
	return {}


## A real Down + Hook from spot onto the guard standing at gx. True once it struck him.
func _strike(spot: Vector2, gx: float) -> bool:
	_trials += 1
	_release_all()
	await _frames(2)
	_guard.global_position = Vector2(gx, _floor_top() - SuperGuard.HALF_HEIGHT)
	_player.respawn_at(spot)
	await _frames(6)
	var hp := _guard.health.hp
	_send(&"move_down", true)
	_send(&"hook", true)
	for f in STRIKE_FRAMES:
		await _frames(1)
		if _guard.health.hp < hp:
			_release_all()
			return true
	_release_all()
	await _frames(40)
	return false


## Strikes, then presses Up + Hook delay frames into the bounce, and swings. Returns what he lands on.
func _bounce_swing(spot: Vector2, gx: float, delay: int, release: float) -> String:
	if not await _strike(spot, gx):
		return "no strike"
	await _frames(delay)
	if _player.is_on_floor():
		return "landed before the press"
	_send(&"move_up", true)
	_send(&"hook", true)
	return await _swing(release)


## Strikes, waits to land, then jumps and presses Up + Hook k frames later: pad style (jump, then Up + Hook) or keyboard
## style (Up and jump together, then Hook). Swings, and returns what he lands on.
func _landed_swing(spot: Vector2, gx: float, k: int, keyboard: bool, release: float) -> String:
	if (await _landing_after_strike(spot, gx)).is_empty():
		return "no landing"
	_send(&"jump", true)
	if keyboard:
		_send(&"move_up", true)
	await _frames(k)
	_send(&"move_up", true)
	_send(&"hook", true)
	return await _swing(release)


## With Up + Hook pressed: waits for the catch, then holds toward the ring's ledge and jumps off once past release
## degrees moving that way. A swing that carries him onto a ledge before that lets go there, which counts as landing on
## it. Returns what he lands on, or why not.
func _swing(release: float) -> String:
	var caught := false
	for f in CATCH_FRAMES:
		await _frames(1)
		if _player.is_swinging():
			caught = true
			break
	_send(&"hook", false)
	_send(&"jump", false)
	if not caught:
		_release_all()
		await _frames(30)
		return "no catch"
	var ring := _player.hooked_ring()
	var toward := -1.0 if ring.anchor().x < _floor().world_rect().get_center().x else 1.0
	_send(&"move_up", false)
	_send(&"move_left" if toward < 0.0 else &"move_right", true)
	var released := false
	var flight: Array[Vector2] = []
	for f in SWING_FRAMES:
		await _frames(1)
		if released:
			flight.append(_player.global_position)
		if _player.is_swinging():
			var offset := _player.global_position - ring.anchor()
			var angle := rad_to_deg(atan2(offset.x * toward, offset.y))
			if not released and angle >= release and _player.velocity.x * toward > 0.0:
				_send(&"jump", true)
				released = true
		elif _player.is_on_floor():
			_release_all()
			var on := _player.standing_on()
			if on is CrackingLedge:
				if released:
					_worst_clearance = minf(_worst_clearance, _margin(on, flight, toward))
				else:
					_early_landings += 1
			return String(on.name) if on else "nothing"
	_release_all()
	return "still in the air"


func _ledges() -> Array[CrackingLedge]:
	var found: Array[CrackingLedge] = []
	for child in _arena.get_children():
		if child is CrackingLedge:
			found.append(child)
	return found


func _standing_ledges() -> Array[CrackingLedge]:
	return _ledges().filter(func(l): return l.state() != CrackingLedge.State.CRUMBLED)


## How much higher than needed a let-go swing that landed on a ledge carried him: the most his feet rose over the top
## of any standing ledge on that wall while over it. Falling short of one ledge of a stack lands him on the one below,
## so a swing fails only by coming down under every ledge it came over.
func _margin(on: CrackingLedge, flight: Array[Vector2], toward: float) -> float:
	var best := -INF
	for ledge in _standing_ledges():
		if ledge.wall_side == on.wall_side:
			best = maxf(best, _clearance_over(ledge, flight, toward))
	return best


## The highest his feet rose over a ledge's top while the front of his body was over it (past its pit-side end),
## along a flight of his positions moving toward its wall. One-way ledges let him rise through from below, so this is
## the height he comes down onto it from.
func _clearance_over(ledge: CrackingLedge, flight: Array[Vector2], toward: float) -> float:
	var lip := ledge.global_position.x - ledge.wall_side * ledge.width / 2.0
	var best := -INF
	for at in flight:
		if (at.x + toward * HALF_WIDTH - lip) * toward >= 0.0:
			best = maxf(best, _ledge_top(ledge) - (at.y + STANDING))
	return best


func _ledge_top(ledge: CrackingLedge) -> float:
	return ledge.global_position.y - CrackingLedge.THICKNESS / 2.0


func _standing_spots(ledge: CrackingLedge) -> Array[Vector2]:
	var left := ledge.global_position.x - ledge.width / 2.0
	var right := ledge.global_position.x + ledge.width / 2.0
	var top := _ledge_top(ledge)
	var spots: Array[Vector2] = []
	var x := left + 16.0
	while x <= right - 16.0:
		spots.append(Vector2(x, top - STANDING))
		x += LEDGE_STEP
	return spots


func _floor() -> Platform:
	return _level.get_node("Floor") as Platform


func _floor_top() -> float:
	return _floor().world_rect().position.y


## Every GUARD_STEP across the floor his middle can reach between the plinths, both ends included.
func _guard_xs() -> Array[float]:
	var half := ((_guard.get_node("CollisionShape2D") as CollisionShape2D).shape as RectangleShape2D).size.x / 2.0
	var low := (_level.get_node("PlinthLeft") as Platform).world_rect().end.x + half
	var high := (_level.get_node("PlinthRight") as Platform).world_rect().position.x - half
	var xs: Array[float] = []
	var x := low
	while x < high:
		xs.append(x)
		x += GUARD_STEP
	xs.append(high)
	return xs


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _send(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)


func _release_all() -> void:
	for action in ACTIONS:
		_send(action, false)


## Reports a failure. Returns true when the run should stop (always, unless surveying).
func _problem(message: String) -> bool:
	_problems += 1
	if _survey:
		print("E2E PROBLEM: " + message)
		return false
	_fail(message)
	return true


func _fail(message: String) -> void:
	printerr("E2E FAIL: " + message)
	quit(1)
