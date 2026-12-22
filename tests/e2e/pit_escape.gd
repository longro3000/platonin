# ABOUTME: End-to-end test of 4-7's oubliette with real key presses: jump + wall kick + air dash off each wall, on the floor
# ABOUTME: and off a guard's head, never gets out, and a plain held Up + Hook swing from every catch spot lands on the stair.
extends SceneTree

const LEVEL_PATH := "res://scenes/levels/level_4_7.tscn"
## Frames the kick may come after the take-off, and the air dash after the kick (every pair is tried).
const KICK_FRAMES := [8, 10, 12, 14, 16, 18, 20, 22, 24]
const DASH_DELAYS := [2, 4, 6, 8, 10, 12, 14, 16, 18, 20]
## Frames after a dash the jump of a dash leap may come, and the frame of its air dash.
const LEAP_JUMP_FRAMES := [1, 2, 3, 4, 5]
const LEAP_DASH_FRAMES := [8, 12, 16, 20, 24, 28]
## Frames an attempt runs on after its last press.
const FOLLOW_FRAMES := 70
## A guard stands this tall: Hopmaru on his head stands this much higher.
const GUARD_HEIGHT := 32.0
const HALF_WIDTH := 14.0
const STANDING := 16.0
## Every attempt together takes far fewer frames than this.
const MAX_FRAMES := 400000
## A plain swing (Up + Hook, then holding the way to the stair) is let go at each of these angles past straight down, and
## from every catch spot each lands on the stair.
const RELEASE_DEGREES := [30.0, 40.0, 50.0]
## From every catch spot, the best of those swings carries his centre at least this far (his own height) over his
## standing height on the stair's low step.
const SWING_CLEARANCE := 32.0
## Catch spots are tried this far apart along the catch floor.
const SPOT_STEP := 8.0
## Frames a missed Hook press may stay buffered: an attempt that missed waits them out before the next.
const HOOK_BUFFER_FRAMES := 30

var _level: Level
var _player: Player
var _guard: Enemy
var _attempts := 0
## The floors Hopmaru may stand on without leaving the oubliette: its floor, anything lower, and the hint's ledge.
var _pit_floor: Platform
var _hint_ledge: Platform


func _initialize() -> void:
	var progress: ProgressStore = root.get_node("Progress")
	progress.use_file("user://e2e_progress.cfg", true)
	# By 4-7 he has every skill the chapters teach: the dash leaps and the swing need them.
	for skill in [&"spear_charge", &"dive_strike", &"hook"]:
		progress.learn_skill(skill)
	_level = load(LEVEL_PATH).instantiate()
	root.add_child(_level)
	_run.call_deferred()


## A script error stops a coroutine without quitting, so a run that goes on too long fails.
func _physics_process(_delta: float) -> bool:
	if Engine.get_physics_frames() > MAX_FRAMES:
		_fail("still running after %d frames" % MAX_FRAMES)
	return false


func _run() -> void:
	await physics_frame
	await physics_frame
	_player = _level.player
	_level.respawned.connect(func() -> void: _fail("Hopmaru fell out of the level at %s" % _player.global_position))
	_level.restarted.connect(func(_fresh: Level) -> void: _fail("the run was lost (hp %d)" % _player.health.hp))
	_guard = _level.get_node("Pack3Guard1")
	_pit_floor = _floor_under(_guard.global_position)
	var hint: Label = _level.find_children("Hint*", "Label", false, false)[0]
	_hint_ledge = _floor_under(Vector2(hint.position.x + hint.size.x / 2.0, hint.position.y + hint.size.y - 8.0))
	# Every foe is held still; all but the guard used as a stepping stone are set far off, out of the way.
	for enemy in LevelFoes.enemies(self):
		enemy.set_physics_process(false)
		enemy.set_process(false)
		if enemy != _guard:
			enemy.global_position = Vector2(-4000.0, -4000.0)
	var top := _pit_floor.world_rect().position.y
	var lever: Node2D = _level.get_node("Lever2")
	var west_face := _wall_x(Vector2(lever.global_position.x, top - STANDING), -1.0)
	var east_face := _wall_x(Vector2(_guard.global_position.x, top - STANDING), 1.0)
	for wall in [[west_face, -1.0, top], [east_face, 1.0, top]] + _sunken_faces(west_face, east_face, top):
		var foot: float = wall[0] - wall[1] * HALF_WIDTH
		for on_guard in [false, true]:
			if await _kick_off_wall(Vector2(foot, wall[2]), wall[1], on_guard):
				return
	# Off the head of a guard at either end of his floor, dash leaps outward.
	for way in [-1.0, 1.0]:
		if await _leap(Vector2(_floor_end(_guard.global_position.x, top, way), top), way, true):
			return
	# Off either end of the hint's ledge (a wall kick may get him up there), dash leaps outward.
	var hint_rect := _hint_ledge.world_rect()
	for way in [-1.0, 1.0]:
		var end := hint_rect.position.x + HALF_WIDTH if way < 0.0 else hint_rect.end.x - HALF_WIDTH
		if await _leap(Vector2(end, hint_rect.position.y), way, false):
			return
	var clearance := await _swing_out(_floor_under(lever.global_position), _level.get_node("Ring3"), _level.get_node("Ledge8"))
	if clearance < 0.0:
		return
	print("E2E PASS: the oubliette held through %d jump, wall kick and air dash attempts (on the floor and off a guard's head)" % _attempts)
	print("E2E PASS: a plain held swing from every catch spot lands on the stair, the best clearing its low step by %.0fpx or more" % clearance)
	quit(0)


## The wall faces of the hollows sunk into the pit floor, between its two walls: [x, the way into the face, floor top].
func _sunken_faces(west_face: float, east_face: float, top: float) -> Array:
	var faces := []
	var low := top + 32.0
	var was_solid := true
	var x := west_face + 2.0
	while x < east_face:
		var solid := _solid(Vector2(x, low))
		if solid != was_solid:
			# Rock gives way to a hollow (a face on its west side) or a hollow meets rock (a face on its east side).
			var inside := x + 8.0 if was_solid else x - 12.0
			faces.append([x - 2.0, -1.0 if was_solid else 1.0, _floor_under(Vector2(inside, low)).world_rect().position.y])
		was_solid = solid
		x += 4.0
	return faces


## Stands Hopmaru on every catch spot along the catch floor within the Hook's reach of the ring (wherever Up + Hook
## catches the ring standing still), then
## swings holding the way to the stair and lets go at each release angle. Returns the smallest, over the catch spots, of
## the best clearance over his standing height on the low step, or -1 once it has failed the test.
func _swing_out(catch_floor: Platform, ring: HookRing, low_step: Platform) -> float:
	var toward := signf(low_step.world_rect().get_center().x - ring.anchor().x)
	var step_standing := low_step.world_rect().position.y - STANDING
	var floor_rect := catch_floor.world_rect()
	var worst := INF
	var spots := 0
	var reach := _player.tuning.hook_reach
	var x := maxf(floor_rect.position.x, ring.anchor().x - reach)
	while x <= minf(floor_rect.end.x, ring.anchor().x + reach):
		var best := -INF
		for release in RELEASE_DEGREES:
			var flight := await _swing_from(Vector2(x, floor_rect.position.y), ring, toward, release)
			if flight.is_empty():
				break
			if not flight.landed is Platform or (flight.landed as Platform).world_rect().position.y > step_standing + STANDING:
				_fail("a plain swing from x %.0f let go at %.0f degrees landed on %s, not the stair" % [x, release,
					flight.landed.name if flight.landed else "nothing"])
				return -1.0
			best = maxf(best, step_standing - flight.top)
		if best > -INF:
			spots += 1
			worst = minf(worst, best)
			if best < SWING_CLEARANCE:
				_fail("a plain swing from x %.0f clears the stair's low step by only %.0fpx" % [x, best])
				return -1.0
		x += SPOT_STEP
	if spots == 0:
		_fail("Up + Hook caught the ring from nowhere on the catch floor")
		return -1.0
	return worst


## One plain swing: stands at the spot, holds Up and taps the Hook; once caught, holds the way to the stair and jumps off
## once past the release angle moving that way. Returns {landed, top} (the floor he lands on and his highest centre in
## the flight), or {} when the Hook didn't catch.
func _swing_from(spot: Vector2, ring: HookRing, toward: float, release: float) -> Dictionary:
	await _stand_at(spot, false)
	_send(&"move_up", true)
	_send(&"hook", true)
	await physics_frame
	_send(&"hook", false)
	await physics_frame
	if not _player.is_swinging():
		_release_all()
		for i in HOOK_BUFFER_FRAMES:
			await physics_frame
		return {}
	_send(&"move_up", false)
	_send(&"move_left" if toward < 0.0 else &"move_right", true)
	var released := false
	var top := INF
	for frame in 300:
		await physics_frame
		if _player.is_swinging():
			var offset := _player.global_position - ring.anchor()
			if not released and rad_to_deg(atan2(offset.x * toward, offset.y)) >= release and _player.velocity.x * toward > 0.0:
				_send(&"jump", true)
				released = true
		elif released:
			top = minf(top, _player.global_position.y)
			if _player.is_on_floor():
				_release_all()
				return {"landed": _player.standing_on(), "top": top}
		else:
			break
	_release_all()
	return {"landed": null, "top": top}


## Stands Hopmaru at the wall's foot (on a guard's head there, when on_guard), then jumps into the wall, kicks off it and
## air dashes back toward it, for every kick and dash timing. Returns true once it has failed the test.
func _kick_off_wall(foot: Vector2, toward: float, on_guard: bool) -> bool:
	for kick in KICK_FRAMES:
		for delay in DASH_DELAYS:
			await _stand_at(foot, on_guard)
			var move := &"move_left" if toward < 0.0 else &"move_right"
			_send(move, true)
			_send(&"jump", true)
			for frame in range(1, kick + delay + FOLLOW_FRAMES):
				if frame == kick - 1:
					_send(&"jump", false)
				elif frame == kick:
					_send(&"jump", true)
				elif frame == kick + delay:
					_send(&"dash", true)
				elif frame == kick + delay + 1:
					_send(&"dash", false)
				await physics_frame
				if _escaped():
					return _fail("kicked off the wall at x %.0f (guard %s, kick frame %d, dash %d later) and stood on %s" % [
						foot.x, on_guard, kick, delay, _player.standing_on().name])
				if frame > kick + delay + 4 and _player.is_on_floor():
					break
			_release_all()
			_attempts += 1
	return false


## At the spot (on a guard's head there, when on_guard), dashes outward, jumps (a dash jump) and air dashes on, for every
## timing. Returns true once it has failed the test.
func _leap(spot: Vector2, toward: float, on_guard: bool) -> bool:
	for jump in LEAP_JUMP_FRAMES:
		for dash in LEAP_DASH_FRAMES:
			await _stand_at(spot, on_guard)
			var move := &"move_left" if toward < 0.0 else &"move_right"
			_send(move, true)
			_send(&"dash", true)
			for frame in range(1, dash + FOLLOW_FRAMES):
				if frame == 1:
					_send(&"dash", false)
				if frame == jump:
					_send(&"jump", true)
				elif frame == dash - 1:
					_send(&"jump", false)
				elif frame == dash:
					_send(&"dash", true)
				elif frame == dash + 1:
					_send(&"dash", false)
				await physics_frame
				if _escaped():
					return _fail("leapt from x %.0f (guard %s, jump frame %d, air dash frame %d) and stood on %s" % [
						spot.x, on_guard, jump, dash, _player.standing_on().name])
				if frame > dash + 4 and _player.is_on_floor():
					break
			_release_all()
			_attempts += 1
	return false


## Puts Hopmaru (and, on_guard, the stepping-stone guard under him) at the spot on the floor top and lets him settle.
func _stand_at(spot: Vector2, on_guard: bool) -> void:
	_release_all()
	var height := STANDING
	if on_guard:
		_guard.global_position = Vector2(spot.x, spot.y - STANDING)
		height += GUARD_HEIGHT
	else:
		_guard.global_position = Vector2(spot.x + 400.0 * (1.0 if spot.x < _guard.global_position.x else -1.0), spot.y - STANDING)
	_player.global_position = Vector2(spot.x, spot.y - height)
	_player.velocity = Vector2.ZERO
	for i in 20:
		await physics_frame


func _escaped() -> bool:
	if not _player.is_on_floor():
		return false
	var under := _player.standing_on()
	if under == null or under == _pit_floor or under == _hint_ledge or under.get_parent() is Enemy:
		return false
	return not (under is Platform and (under as Platform).world_rect().position.y >= _pit_floor.world_rect().position.y)


func _floor_under(point: Vector2) -> Platform:
	var query := PhysicsRayQueryParameters2D.create(point, point + Vector2(0.0, 200.0), Combat.WORLD_LAYER,
		[_player.get_rid(), _guard.get_rid()])
	var hit := _level.get_world_2d().direct_space_state.intersect_ray(query)
	return hit.collider as Platform if not hit.is_empty() else null


## How far the guard's floor runs from x the given way before it ends or meets a wall, less a guard's half width.
func _floor_end(x: float, top: float, way: float) -> float:
	while _solid(Vector2(x + way * 4.0, top + 4.0)) and not _solid(Vector2(x + way * 4.0, top - STANDING)):
		x += way * 4.0
	return x - way * 16.0


func _solid(point: Vector2) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = point
	query.collision_mask = Combat.WORLD_LAYER
	return not _level.get_world_2d().direct_space_state.intersect_point(query, 1).is_empty()


## The x of the first wall face from a point along its row, the given way.
func _wall_x(from: Vector2, way: float) -> float:
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(way * 3000.0, 0.0), Combat.WORLD_LAYER,
		[_player.get_rid(), _guard.get_rid()])
	var hit := _level.get_world_2d().direct_space_state.intersect_ray(query)
	return hit.position.x


func _send(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)


func _release_all() -> void:
	for action in [&"move_left", &"move_right", &"move_up", &"jump", &"dash", &"hook"]:
		_send(action, false)


func _fail(message: String) -> bool:
	printerr("E2E FAIL: " + message)
	quit(1)
	return true
