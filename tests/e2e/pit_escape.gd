# ABOUTME: End-to-end test of 4-7's oubliette with real key presses: kick chains up each wall (on the floor and off a guard's
# ABOUTME: head) never get out, a held Up + Hook swing lands on the stair, and no jump rises up through or onto a step from below.
extends SceneTree

const LEVEL_PATH := "res://scenes/levels/level_4_7.tscn"
## Frames the first kick may come after the take-off, and each air dash after its kick (every pair is tried).
const KICK_FRAMES := [8, 12, 16, 20, 24]
const DASH_DELAYS := [4, 8, 12, 16, 20, 24]
## Kick chains are tried up to this many kicks long (kick, air dash, kick, ...).
const MAX_KICKS := 4
## Frames a kick chain may run before it is over.
const CHAIN_FRAMES := 300
## Frames after a dash the jump of a dash leap may come, and the frame of its air dash.
const LEAP_JUMP_FRAMES := [1, 2, 3, 4, 5]
const LEAP_DASH_FRAMES := [8, 12, 16, 20, 24, 28]
## Frames an attempt runs on after its last press.
const FOLLOW_FRAMES := 70
## A guard stands this tall: Hopmaru on his head stands this much higher.
const GUARD_HEIGHT := 32.0
## Hopmaru stands this far in from a wall or a floor's end (a little under his body's half width).
const HALF_WIDTH := 14.0
const STANDING := 16.0
## Every attempt together takes far fewer frames than this.
const MAX_FRAMES := 1200000
## A plain swing (Up + Hook, then holding the way to the stair) is let go at each of these angles past straight down, and
## from every catch spot each lands on the stair.
const RELEASE_DEGREES := [20.0, 30.0, 40.0, 50.0]
## Each of those swings, from every catch spot, carries his centre at least this far (half his height) over his
## standing height on the stair's low step.
const SWING_CLEARANCE := 16.0
## Catch spots are tried this far apart along the catch floor.
const SPOT_STEP := 8.0
## Frames a missed Hook press may stay buffered: an attempt that missed waits them out before the next.
const HOOK_BUFFER_FRAMES := 30
## Hopmaru's body is this many px either side of his centre, and a maze cell is this wide.
const BODY_HALF := 16.0
const CELL := 64.0
## Jumps off the stair's low step take off from spots this far apart along it.
const STAIR_STEP := 8.0
## Frames after he is first seen off an edge that a coyote jump is tried at: every frame its press still fires a jump
## in (coyote time is 0.1 s, less the frames it takes to see him off the edge and for the press to land).
const COYOTE_FRAMES := [0, 1, 2, 3, 4]
## Running toward the high step, he dashes from this far short of the low step's edge, so the dash carries him off it.
const DASH_SHORT := 40.0
## Frames a jump off the low step may run before it is over.
const STAIR_JUMP_FRAMES := 200
## Jumps toward the stair off the catch floor take off within this far of its edge.
const CATCH_RUN_UP := 160.0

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
	# The stair's low step hangs under the ring, so the swing's way out is the floor straight below it.
	var ring: HookRing = _level.get_node("Ring3")
	var stair_jumps := await _stair_jumps(_floor_under(ring.anchor()))
	if stair_jumps < 0:
		return
	var catch_jumps := await _catch_floor_jumps(_floor_under(lever.global_position), _floor_under(ring.anchor()))
	if catch_jumps.is_empty():
		return
	var clearance := await _swing_out(_floor_under(lever.global_position), ring, _floor_under(ring.anchor()))
	if clearance.is_empty():
		return
	print("E2E PASS: the oubliette held through %d kick chain and dash leap attempts (on the floor and off a guard's head)" % _attempts)
	print("E2E PASS: %d jumps off the catch floor toward the stair (standing, overhanging, running, dash, coyote) never landed on its low step (head at most %.0fpx up into its end, feet %.0fpx under its top at the closest) and rose up through no other one-way step" % [catch_jumps.tried, catch_jumps.head_in, catch_jumps.feet_under])
	print("E2E PASS: %d jumps off the stair's low step (standing, dash, running, coyote) rose up through no one-way step, and one lands on the high step" % stair_jumps)
	print("E2E PASS: a plain held swing from every catch spot lands on the stair; worst clearance over its low step by release angle: %s" % ", ".join(
		RELEASE_DEGREES.map(func(degrees: float) -> String: return "%.0f deg %.0fpx" % [degrees, clearance[degrees]])))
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
## catches the ring standing still), then swings holding the way to the stair and lets go at each release angle. Returns
## the worst clearance over his standing height on the low step at each release angle, or {} once it has failed the test.
func _swing_out(catch_floor: Platform, ring: HookRing, low_step: Platform) -> Dictionary:
	var toward := signf(low_step.world_rect().get_center().x - ring.anchor().x)
	var step_standing := low_step.world_rect().position.y - STANDING
	var floor_rect := catch_floor.world_rect()
	var worst := {}
	var reach := _player.tuning.hook_reach
	var x := maxf(floor_rect.position.x, ring.anchor().x - reach)
	while x <= minf(floor_rect.end.x, ring.anchor().x + reach):
		for release in RELEASE_DEGREES:
			var flight := await _swing_from(Vector2(x, floor_rect.position.y), ring, toward, release)
			if flight.is_empty():
				break
			if not flight.landed is Platform or (flight.landed as Platform).world_rect().position.y > step_standing + STANDING:
				_fail("a plain swing from x %.0f let go at %.0f degrees landed on %s, not the stair" % [x, release,
					flight.landed.name if flight.landed else "nothing"])
				return {}
			var clearance: float = step_standing - flight.top
			if clearance < SWING_CLEARANCE:
				_fail("a plain swing from x %.0f let go at %.0f degrees clears the stair's low step by only %.0fpx" % [x,
					release, clearance])
				return {}
			worst[release] = minf(worst.get(release, INF), clearance)
		x += SPOT_STEP
	if worst.is_empty():
		_fail("Up + Hook caught the ring from nowhere on the catch floor")
	return worst


## One plain swing: stands at the spot, holds Up and taps the Hook; once caught, holds the way to the stair and jumps off
## once past the release angle moving that way. Returns {landed, top} (the floor he lands on and his highest centre in
## the flight), or {} when the Hook didn't catch.
func _swing_from(spot: Vector2, ring: HookRing, toward: float, release: float) -> Dictionary:
	await _stand_at(spot, false)
	RealInput.send(&"move_up", true)
	RealInput.send(&"hook", true)
	await physics_frame
	RealInput.send(&"hook", false)
	await physics_frame
	if not _player.is_swinging():
		_release_all()
		for i in HOOK_BUFFER_FRAMES:
			await physics_frame
		return {}
	RealInput.send(&"move_up", false)
	RealInput.send(&"move_left" if toward < 0.0 else &"move_right", true)
	var released := false
	var top := INF
	for frame in 300:
		await physics_frame
		if _player.is_swinging():
			var offset := _player.global_position - ring.anchor()
			if not released and rad_to_deg(atan2(offset.x * toward, offset.y)) >= release and _player.velocity.x * toward > 0.0:
				RealInput.send(&"jump", true)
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


## Off the stair's low step, toward its high step: a jump from standing on every spot along it (holding that way, or
## straight up then drifting that way), a dash jump from every spot, a running jump from every take-off spot, and a jump
## in coyote time after running or dashing off its edge. None may rise up through any stair step that is still a
## one-way ledge, and a jump without the Hook (standing, running or dash) must land on the high step's top. Returns how
## many jumps it tried, or -1 once it has failed the test.
func _stair_jumps(low_step: Platform) -> int:
	var low := low_step.world_rect()
	var high_step := _high_step(low)
	if high_step == null:
		_fail("found no high step a cell up from the stair's low step (%s), within three cells of it" % low_step.name)
		return -1
	var toward := signf(high_step.world_rect().get_center().x - low.get_center().x)
	var slabs := _one_way_steps(low)
	var stand := low.position.y - STANDING
	var near := low.position.x if toward < 0.0 else low.end.x
	var far := low.end.x if toward < 0.0 else low.position.x
	var run_from := Vector2(far + toward * BODY_HALF, stand)
	var tried := 0
	var reached := 0
	var spots := []
	var x := low.position.x + 2.0
	while x <= low.end.x - 2.0:
		spots.append(x)
		x += STAIR_STEP
	for spot in spots:
		for drift_at in [0, 12]:
			# A standing jump holding toward the high step (drift_at 0), or straight up and then drifting that way.
			var what := "off the stair's low step, a standing jump from x %.0f%s" % [spot,
				"" if drift_at == 0 else ", drifting from frame %d" % drift_at]
			var flight := await _stair_jump(Vector2(spot, stand), what, slabs, func(frame: int) -> void:
				if frame == 0:
					RealInput.send(&"jump", true)
				if frame == drift_at:
					_hold(toward))
			if flight.is_empty():
				return -1
			tried += 1
			reached += int(flight.landed == high_step)
		# A dash toward the high step from the spot, and a jump straight after it (a dash jump, carrying dash speed).
		var dash_jump := await _stair_jump(Vector2(spot, stand), "off the stair's low step, a dash jump from x %.0f" % spot, slabs,
			func(frame: int) -> void:
				_hold(toward)
				RealInput.send(&"dash", frame == 0)
				if frame == 2:
					RealInput.send(&"jump", true))
		if dash_jump.is_empty():
			return -1
		tried += 1
		reached += int(dash_jump.landed == high_step)
		# Running from the far end, a jump on passing the spot.
		if (spot - run_from.x) * toward > 0.0:
			var what := "off the stair's low step, a running jump at x %.0f" % spot
			var running := await _stair_jump(run_from, what, slabs, func(_frame: int) -> void:
				_hold(toward)
				if (_player.global_position.x - spot) * toward >= 0.0:
					RealInput.send(&"jump", true))
			if running.is_empty():
				return -1
			tried += 1
			reached += int(running.landed == high_step)
	if reached == 0:
		_fail("no standing, running or dash jump off the stair's low step (%s) landed on its high step (%s)" % [
			low_step.name, high_step.name])
		return -1
	for late in COYOTE_FRAMES:
		for dashed in [false, true]:
			# Running (or air dashing just short of the edge) off the low step's edge, then a jump late frames after.
			var left_at := [-1]
			var what := "off the stair's low step, a jump %d frames after %s off its edge" % [late,
				"dashing" if dashed else "running"]
			var flight := await _stair_jump(run_from, what, slabs, func(frame: int) -> void:
				_hold(toward)
				if dashed and frame > 0 and _player.is_on_floor() and (near - _player.global_position.x) * toward <= DASH_SHORT:
					RealInput.send(&"dash", true)
				else:
					RealInput.send(&"dash", false)
				if left_at[0] < 0 and frame > 2 and not _player.is_on_floor():
					left_at[0] = frame
				if left_at[0] >= 0 and frame >= left_at[0] + late:
					RealInput.send(&"jump", true))
			if flight.is_empty():
				return -1
			if left_at[0] < 0 or not flight.rose:
				_fail("%s never happened (%s)" % [what, "he never left the step" if left_at[0] < 0 else "no jump fired"])
				return -1
			tried += 1
	return tried


## Off the catch floor's edge toward the stair's low step, which hangs past it: a jump from standing at every spot
## near the edge (his body overhanging it, or not; straight up, or holding toward the step), a running jump at every
## take-off spot, a dash jump from every spot, and a jump in coyote time after running or dashing off the edge. None
## may bring his feet over the low step's top, so none lands on it from below and the Hook stays the way up. His head
## may poke up into the low step's end: the ring swing pins it right beside the catch floor, and no layout keeps that
## end out of a jump's reach. None may rise up through any other stair step that is still a one-way ledge. Returns
## {tried, head_in, feet_under} (how many jumps it tried, how far up past the low step's underside his head came, and
## how close his feet came under its top, while over it), or {} once it has failed the test.
func _catch_floor_jumps(catch_floor: Platform, low_step: Platform) -> Dictionary:
	var floor_rect := catch_floor.world_rect()
	var low := low_step.world_rect()
	var toward := signf(low.get_center().x - floor_rect.get_center().x)
	var edge := floor_rect.position.x if toward < 0.0 else floor_rect.end.x
	var slabs := _one_way_steps(low).filter(func(step: Platform) -> bool: return step != low_step)
	var stand := floor_rect.position.y - STANDING
	var run_from := Vector2(edge - toward * CATCH_RUN_UP, stand)
	var tried := 0
	var head_in := 0.0
	var feet_under := INF
	# In from the edge by this much (less than nothing: his body overhangs it).
	var inset := -(BODY_HALF - 2.0)
	while inset <= CATCH_RUN_UP - STAIR_STEP:
		var spot := edge - toward * inset
		var at := "off the catch floor, %s from x %.0f"
		var cases := [
			[at % ["a straight jump", spot], func(frame: int) -> void:
				RealInput.send(&"jump", frame == 0 or _player.velocity.y < 0.0)],
			[at % ["a jump toward the stair", spot], func(frame: int) -> void:
				_hold(toward)
				RealInput.send(&"jump", true)],
			[at % ["a dash jump toward the stair", spot], func(frame: int) -> void:
				_hold(toward)
				RealInput.send(&"dash", frame == 0)
				if frame == 2:
					RealInput.send(&"jump", true)],
		]
		for case in cases:
			var flight := await _stair_jump(Vector2(spot, stand), case[0], slabs, case[1], low_step)
			if flight.is_empty():
				return {}
			tried += 1
			head_in = maxf(head_in, flight.head_in)
			feet_under = minf(feet_under, flight.feet_under)
		if (spot - run_from.x) * toward > 0.0:
			var running := await _stair_jump(run_from, "off the catch floor, a running jump at x %.0f" % spot, slabs,
				func(_frame: int) -> void:
					_hold(toward)
					if (_player.global_position.x - spot) * toward >= 0.0:
						RealInput.send(&"jump", true), low_step)
			if running.is_empty():
				return {}
			tried += 1
			head_in = maxf(head_in, running.head_in)
			feet_under = minf(feet_under, running.feet_under)
		inset += STAIR_STEP
	for late in COYOTE_FRAMES:
		for dashed in [false, true]:
			var left_at := [-1]
			var what := "off the catch floor, a jump %d frames after %s off its edge" % [late,
				"dashing" if dashed else "running"]
			var flight := await _stair_jump(run_from, what, slabs, func(frame: int) -> void:
				_hold(toward)
				RealInput.send(&"dash", dashed and frame > 0 and _player.is_on_floor() and
					(edge - _player.global_position.x) * toward <= DASH_SHORT)
				if left_at[0] < 0 and frame > 2 and not _player.is_on_floor():
					left_at[0] = frame
				if left_at[0] >= 0 and frame >= left_at[0] + late:
					RealInput.send(&"jump", true), low_step)
			if flight.is_empty():
				return {}
			if left_at[0] < 0 or not flight.rose:
				_fail("%s never happened (%s)" % [what, "he never left the floor" if left_at[0] < 0 else "no jump fired"])
				return {}
			tried += 1
			head_in = maxf(head_in, flight.head_in)
			feet_under = minf(feet_under, flight.feet_under)
	return {"tried": tried, "head_in": head_in, "feet_under": feet_under}


## The stair's high step: the first floor whose top is a cell over the low step's, beside either end of it (nearest
## first) within three cells.
func _high_step(low: Rect2) -> Platform:
	var top := low.position.y - CELL
	var gap := STAIR_STEP
	while gap <= CELL * 3.0:
		for x in [low.position.x - gap, low.end.x + gap]:
			var query := PhysicsRayQueryParameters2D.create(Vector2(x, top - STAIR_STEP), Vector2(x, top + STAIR_STEP),
				Combat.WORLD_LAYER, [_player.get_rid(), _guard.get_rid()])
			var hit := _level.get_world_2d().direct_space_state.intersect_ray(query)
			if not hit.is_empty() and hit.collider is Platform:
				return hit.collider
		gap += STAIR_STEP
	return null


## The stair steps that are still one-way ledges: every one-way ledge within two cells of the low step (itself included).
func _one_way_steps(low: Rect2) -> Array:
	var near := low.grow(CELL * 2.0)
	var steps := []
	# find_children's type filter knows only engine classes, so the Platform script is checked here.
	for node in _level.find_children("*", "", true, false):
		var platform := node as Platform
		if platform != null and platform.one_way and near.intersects(platform.world_rect()):
			steps.append(platform)
	return steps


## Stands Hopmaru at the spot and runs the presses each frame until he lands again. Fails the test, naming the jump by
## what, if, rising, his body pokes up through any of the slabs from under it (his feet still below its underside, his
## head above it), or if his feet ever come over the top of out_of_reach (a ledge he starts under) while he is over it,
## so he would land on it from below. Returns {landed, rose, head_in, feet_under} (the floor he lands on, whether he moved
## up in the air at all, and how far up past out_of_reach's underside his head came and how close his feet came under its
## top, while over it), or {} once it has failed the test.
func _stair_jump(spot: Vector2, what: String, slabs: Array, press: Callable, out_of_reach: Platform = null) -> Dictionary:
	await _stand_at(spot, false)
	var airborne := false
	var rose := false
	var head_in := 0.0
	var feet_under := INF
	for frame in STAIR_JUMP_FRAMES:
		press.call(frame)
		await physics_frame
		rose = rose or (not _player.is_on_floor() and _player.velocity.y < 0.0)
		var body := Rect2(_player.global_position - Vector2(BODY_HALF, BODY_HALF), Vector2(BODY_HALF, BODY_HALF) * 2.0)
		if out_of_reach != null:
			var reach := out_of_reach.world_rect()
			var across := minf(reach.end.x, body.end.x) - maxf(reach.position.x, body.position.x)
			if across > 0.5:
				head_in = maxf(head_in, reach.end.y - body.position.y)
				feet_under = minf(feet_under, body.end.y - reach.position.y)
				if body.end.y <= reach.position.y or _player.standing_on() == out_of_reach:
					_release_all()
					_fail("%s landed on %s from below (feet %.0fpx over its top, over %.0fpx of it)" % [what,
						out_of_reach.name, reach.position.y - body.end.y, across])
					return {}
		for slab: Platform in slabs:
			var rect := slab.world_rect()
			var over := minf(rect.end.x, body.end.x) - maxf(rect.position.x, body.position.x)
			if _player.velocity.y < 0.0 and over > 0.5 and body.end.y > rect.end.y and body.position.y < rect.end.y:
				_release_all()
				_fail("%s rose up through %s (head %.0fpx into it, over %.0fpx of it)" % [what, slab.name,
					rect.end.y - body.position.y, over])
				return {}
		if not _player.is_on_floor():
			airborne = true
		elif airborne:
			break
	_release_all()
	return {"landed": _player.standing_on(), "rose": rose, "head_in": head_in, "feet_under": feet_under}


## Stands Hopmaru at the wall's foot (on a guard's head there, when on_guard), then climbs it by kick chains: jump into
## the wall, kick off it, air dash back into it and kick again on touching it, up to every chain length. After the
## chain's last kick he holds on toward the wall or steers away from it (and air dashes that way), for every kick and
## dash timing. Returns true once it has failed the test.
func _kick_off_wall(foot: Vector2, toward: float, on_guard: bool) -> bool:
	for kicks in range(1, MAX_KICKS + 1):
		for steer in [toward, -toward]:
			for kick in KICK_FRAMES:
				for delay in DASH_DELAYS:
					if await _kick_chain(foot, toward, on_guard, kicks, kick, delay, steer):
						return true
	return false


## One kick chain of the given length: the first kick on the kick frame, each air dash delay frames after its kick, each
## later kick on touching the wall again. Returns true once it has failed the test.
func _kick_chain(foot: Vector2, toward: float, on_guard: bool, kicks: int, kick: int, delay: int, steer: float) -> bool:
	await _stand_at(foot, on_guard)
	_hold(toward)
	RealInput.send(&"jump", true)
	var done := 0
	var dash_at := -1
	var waiting := false
	for frame in range(1, CHAIN_FRAMES):
		var touching := _player.wall_side() != 0.0 and not _player.is_on_floor()
		if frame == kick - 1:
			RealInput.send(&"jump", false)
		if frame == kick or (waiting and touching):
			RealInput.send(&"jump", true)
			done += 1
			waiting = false
			dash_at = frame + delay
			if done == kicks:
				_hold(steer)
		elif frame == dash_at - 1:
			RealInput.send(&"jump", false)
		elif frame == dash_at:
			RealInput.send(&"dash", true)
		elif frame == dash_at + 1:
			RealInput.send(&"dash", false)
			waiting = done < kicks
		await physics_frame
		if _escaped():
			return _fail("climbed the wall at x %.0f by %d kicks (guard %s, first kick frame %d, dashes %d after each, then %s) and stood on %s" % [
				foot.x, kicks, on_guard, kick, delay, "on" if steer == toward else "away", _player.standing_on().name])
		if frame > kick + 4 and _player.is_on_floor():
			break
	_release_all()
	_attempts += 1
	return false


## Holds the move key the given way (and lets go of the other).
func _hold(way: float) -> void:
	RealInput.send(&"move_left", way < 0.0)
	RealInput.send(&"move_right", way > 0.0)


## At the spot (on a guard's head there, when on_guard), dashes outward, jumps (a dash jump) and air dashes on, for every
## timing. Returns true once it has failed the test.
func _leap(spot: Vector2, toward: float, on_guard: bool) -> bool:
	for jump in LEAP_JUMP_FRAMES:
		for dash in LEAP_DASH_FRAMES:
			await _stand_at(spot, on_guard)
			var move := &"move_left" if toward < 0.0 else &"move_right"
			RealInput.send(move, true)
			RealInput.send(&"dash", true)
			for frame in range(1, dash + FOLLOW_FRAMES):
				if frame == 1:
					RealInput.send(&"dash", false)
				if frame == jump:
					RealInput.send(&"jump", true)
				elif frame == dash - 1:
					RealInput.send(&"jump", false)
				elif frame == dash:
					RealInput.send(&"dash", true)
				elif frame == dash + 1:
					RealInput.send(&"dash", false)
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


func _release_all() -> void:
	RealInput.release([&"move_left", &"move_right", &"move_up", &"jump", &"dash", &"hook"])


func _fail(message: String) -> bool:
	printerr("E2E FAIL: " + message)
	quit(1)
	return true
