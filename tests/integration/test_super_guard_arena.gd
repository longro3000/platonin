# ABOUTME: Integration tests for 4-8, the Super Guard's pit: its ledges and rings fit the Hook's reach, phase 2 charges
# ABOUTME: crack and crumble ledges (never the highest), beating him frees Kasumi from her cage, and a lost run resets it.
extends GutTest

const LEVEL_PATH := "res://scenes/levels/level_4_8.tscn"
const CHAPTER_FOUR_PATH := "res://resources/chapter_4.tres"
const ACTIONS := ["move_left", "move_right", "move_up", "move_down", "jump", "dash", "slash", "throw", "hook"]
## Hopmaru's center stands this far above what he stands on, and his body reaches this far either side of it.
const STANDING_HEIGHT := 16.0
const PLAYER_HALF_WIDTH := 16.0
## The floor is sampled this far apart, standing spots on a ledge this far apart.
const FLOOR_STEP := 32.0
const LEDGE_STEP := 8.0
## A Hook strike bounces Hopmaru up off the guard at this speed (player.gd's strike), so the swing tests start there.
const BOUNCE_SPEED := 260.0
## A plain held swing (no pumping) is let go at each of these angles past straight down, toward its ledge. From the
## spots right under a ring the swing tops out a little over 30 degrees.
const RELEASE_DEGREES := [15.0, 25.0, 30.0]
## Frames a swing or a kick may take before it has failed.
const MOVE_FRAMES := 240
## How high a ledge may stand over the floor and still be a wall kick up: a held jump at the wall and a kick off it near
## the jump's top lift his feet about 150px, so this leaves room to land.
const WALL_KICK_HEIGHT := 140.0

var level: Level
var fresh: Level


func before_each() -> void:
	Progress.clear()
	Engine.time_scale = 1.0
	fresh = null
	level = await _open(true)


func after_each() -> void:
	_release_all()
	for node in [level, fresh]:
		if is_instance_valid(node):
			node.free()
	for group in ["damage_numbers", "hit_sparks", "tile_drops", "thrown_stars", "dash_shadows"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()
	Progress.clear()
	Engine.time_scale = 1.0


## Opens 4-8. A replay skips the intro, so the fight starts as soon as Hopmaru walks in.
func _open(replay: bool) -> Level:
	var opened: Level = load(LEVEL_PATH).instantiate()
	opened.is_replay = replay
	add_child(opened)
	opened.restarted.connect(func(next: Level) -> void: fresh = next)
	await wait_physics_frames(3)
	return opened


func _arena(of: Level = level) -> BossArena:
	return of.boss_arena


func _guard(of: Level = level) -> SuperGuard:
	return _arena(of).boss() as SuperGuard


func _cage(of: Level = level) -> KasumiCage:
	return _arena(of).get_node("KasumiCage") as KasumiCage


func _ledges(of: Level = level) -> Array[CrackingLedge]:
	var found: Array[CrackingLedge] = []
	for child in _arena(of).get_children():
		if child is CrackingLedge:
			found.append(child)
	return found


func _highest(ledges: Array[CrackingLedge]) -> CrackingLedge:
	var best: CrackingLedge = null
	for ledge in ledges:
		if best == null or _ledge_top(ledge) < _ledge_top(best):
			best = ledge
	return best


func _rings(of: Level = level) -> Array[HookRing]:
	var found: Array[HookRing] = []
	for child in of.get_children():
		if child is HookRing:
			found.append(child)
	return found


func _floor(of: Level = level) -> Platform:
	return of.get_node("Floor") as Platform


func _floor_top() -> float:
	return _floor().world_rect().position.y


func _ledge_rect(ledge: CrackingLedge) -> Rect2:
	var size := Vector2(ledge.width, CrackingLedge.THICKNESS)
	return Rect2(ledge.global_position - size / 2.0, size)


func _ledge_top(ledge: CrackingLedge) -> float:
	return _ledge_rect(ledge).position.y


## Where Hopmaru stands on a ledge: every LEDGE_STEP along it, his body on it.
func _standing_spots(ledge: CrackingLedge) -> Array[Vector2]:
	var rect := _ledge_rect(ledge)
	var spots: Array[Vector2] = []
	var x := rect.position.x + PLAYER_HALF_WIDTH
	while x <= rect.end.x - PLAYER_HALF_WIDTH:
		spots.append(Vector2(x, rect.position.y - STANDING_HEIGHT))
		x += LEDGE_STEP
	return spots


## Every solid rect the Hook's sight is stopped by: the level's rock, the arena's gates, and its ledges but `except`.
func _solids(except: CrackingLedge = null) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for child in level.get_children():
		if child is Platform:
			rects.append((child as Platform).world_rect())
	for gate in [_arena().entry_gate(), _arena().exit_gate()]:
		rects.append(gate.world_rect())
	for ledge in _ledges():
		if ledge != except:
			rects.append(_ledge_rect(ledge))
	return rects


## True when a solid rect (but the ledge stood on) lies across the straight line between two points.
func _blocked(from: Vector2, to: Vector2, except: CrackingLedge = null) -> bool:
	for rect in _solids(except):
		if rect.has_point(from) or rect.has_point(to):
			return true
		var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
		for i in corners.size():
			if Geometry2D.segment_intersects_segment(from, to, corners[i], corners[(i + 1) % corners.size()]) != null:
				return true
	return false


func _tuning() -> MovementTuning:
	return level.player.tuning


## The ring Up + Hook catches from a spot (the nearest in reach and cone overhead, in plain sight), or null.
func _ring_caught_from(spot: Vector2) -> HookRing:
	var seen: Array[HookRing] = []
	var points: Array[Vector2] = []
	for ring in _rings():
		if not _blocked(spot, ring.anchor()):
			seen.append(ring)
			points.append(ring.anchor())
	var picked := HookAim.pick(spot, Vector2.UP, points, _tuning().hook_reach, _tuning().hook_cone_degrees)
	return seen[picked] if picked >= 0 else null


## The ledge a ring leads to: the one with a standing spot nearest the ring, if that spot is in the Hook's reach of it.
func _ledge_led_to(ring: HookRing) -> CrackingLedge:
	var best: CrackingLedge = null
	var best_distance := INF
	for ledge in _ledges():
		for spot in _standing_spots(ledge):
			var distance := spot.distance_to(ring.anchor())
			if distance <= _tuning().hook_reach and distance < best_distance:
				best = ledge
				best_distance = distance
	return best


## Where a Hook strike leaves Hopmaru over a floor spot: level with the point where the pull met the guard.
func _bounce_y() -> float:
	return _floor_top() - SuperGuard.HALF_HEIGHT - _tuning().hook_contact


## The floor spots, every FLOOR_STEP from wall to wall, at the height a Hook strike leaves him.
func _floor_spots() -> Array[Vector2]:
	var rect := _floor().world_rect()
	var spots: Array[Vector2] = []
	var x := rect.position.x + PLAYER_HALF_WIDTH
	while x <= rect.end.x - PLAYER_HALF_WIDTH:
		spots.append(Vector2(x, _bounce_y()))
		x += FLOOR_STEP
	return spots


## The ledge over a floor x (its slab right above), lowest first, or null.
func _ledge_over(x: float) -> CrackingLedge:
	var lowest: CrackingLedge = null
	for ledge in _ledges():
		var rect := _ledge_rect(ledge)
		if x >= rect.position.x and x <= rect.end.x and (lowest == null or _ledge_top(ledge) > _ledge_top(lowest)):
			lowest = ledge
	return lowest


func _send(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _release_all() -> void:
	for action in ACTIONS:
		Input.action_release(action)


## Walks Hopmaru into the arena onto the entry ledge, which starts the fight (at once on a replay).
func _enter(of: Level = level) -> void:
	of.player.respawn_at(Vector2(_arena(of).trigger_x + 40.0, of.spawn_point.global_position.y))
	await wait_physics_frames(3)


## Stands Hopmaru on a ledge, its middle, and lets him settle there.
func _stand_on(ledge: CrackingLedge, of: Level = level) -> void:
	var rect := _ledge_rect(ledge)
	of.player.respawn_at(Vector2(rect.get_center().x, rect.position.y - STANDING_HEIGHT))
	await wait_physics_frames(4)


## Waits until check() holds, at most seconds; returns whether it did.
func _wait_until(check: Callable, seconds: float) -> bool:
	var frames := int(seconds * 60.0)
	for i in frames:
		if check.call():
			return true
		await wait_physics_frames(1)
	return check.call()


## Holds the guard still far out of the pit, for tests of Hopmaru's own moves.
func _park_guard() -> void:
	_guard().set_physics_process(false)
	_guard().global_position = Vector2(-4000.0, -4000.0)


## Brings his health down through his hurtbox (shuriken chips) until he has hp left.
func _chip_to(hp: int, of: Level = level) -> void:
	var hurtbox: SuperGuardHurtbox = _guard(of).get_node("Hurtbox")
	while _guard(of).health.hp > hp:
		hurtbox.take_hit(1, 1.0)


# --- the chapter ---

func test_is_boss_fight_covers_semi_boss_levels() -> void:
	var four: Chapter = load(CHAPTER_FOUR_PATH)
	assert_true(four.is_boss_fight(LEVEL_PATH))
	assert_false(four.is_boss(LEVEL_PATH), "the chapter's final boss waits at 4-12")
	assert_eq(four.boss_level, "")
	assert_eq(four.semi_boss_levels, PackedStringArray([LEVEL_PATH]))
	assert_eq(four.boss_fight_levels(), PackedStringArray([LEVEL_PATH]))
	assert_eq(four.levels[-1], LEVEL_PATH, "until the temple climb is built, 4-8 ends the chapter")
	assert_eq(four.map_stops.size(), four.levels.size())
	assert_string_starts_with(level.level_label.text, "4-8  ")
	assert_eq(_guard().tuning.display_name, "Super Guard")
	assert_eq(_guard().tuning.skill, &"", "he teaches nothing")


# --- the pit ---

func test_five_one_way_ledges_on_both_walls_and_only_the_highest_never_breaks() -> void:
	var ledges := _ledges()
	assert_eq(ledges.size(), 5)
	var sides := {}
	for ledge in ledges:
		sides[ledge.wall_side] = true
		assert_true(ledge.is_in_group(Player.SEE_THROUGH_GROUP), "%s is see-through for the Hook" % ledge.name)
		assert_true((ledge.get_node("CollisionShape2D") as CollisionShape2D).one_way_collision, "%s is one-way" % ledge.name)
		var rect := _ledge_rect(ledge)
		var wall_x := _floor().world_rect().position.x if ledge.wall_side < 0 else _floor().world_rect().end.x
		var touching := rect.position.x if ledge.wall_side < 0 else rect.end.x
		assert_almost_eq(touching, wall_x, 0.5, "%s juts from its wall" % ledge.name)
	assert_eq(sides.keys().size(), 2, "ledges stand out from both walls")
	var highest := _highest(ledges)
	for ledge in ledges:
		if ledge != highest:
			assert_lt(_ledge_top(highest), _ledge_top(ledge), "%s is lower than the highest ledge" % ledge.name)
		assert_eq(ledge.unbreakable, ledge == highest, "%s: only the highest never breaks" % ledge.name)


func test_hopmaru_comes_in_high_on_a_ledge_and_leaves_by_a_low_gate() -> void:
	await _enter()
	await wait_seconds(_arena().gate_time + 0.1)
	assert_true(_arena().is_closed(_arena().entry_gate()), "the entry gate shuts behind him")
	var entry := _arena().entry_gate().world_rect()
	var entry_ledge: CrackingLedge = null
	for ledge in _ledges():
		if ledge.wall_side < 0 and absf(_ledge_top(ledge) - entry.end.y) < 0.5:
			entry_ledge = ledge
	assert_not_null(entry_ledge, "the entry gate opens onto a ledge on the left wall")
	if entry_ledge:
		assert_lt(entry.end.y, _floor_top() - 200.0, "high above the floor")
		assert_lt(entry.position.x, _ledge_rect(entry_ledge).position.x, "the gate stands in the wall")
	var exit := _arena().exit_gate().world_rect()
	assert_almost_eq(exit.end.y, _floor_top(), 0.5, "the exit gate stands on the pit's floor")
	assert_gte(exit.position.x, _floor().world_rect().end.x - 0.5, "in the right wall")
	assert_lt(_arena().trigger_x, _ledge_rect(entry_ledge).end.x if entry_ledge else 0.0,
		"stepping onto the entry ledge starts the fight")


func test_the_cage_hangs_over_the_middle_with_kasumi_inside() -> void:
	var cage := _cage()
	var pit := _floor().world_rect()
	assert_almost_eq(cage.global_position.x, pit.get_center().x, 64.0, "over the middle of the pit")
	assert_lt(cage.global_position.y, _floor_top() - 200.0, "hung high")
	assert_false(cage.is_open())
	assert_false(cage.kasumi().is_following(), "she waits in the cage")
	assert_eq((cage.kasumi().get_node("Sprite") as AnimatedSprite2D).animation, &"caged")
	assert_lt(cage.z_index, 0, "the cage hangs behind Hopmaru and the guard")


func test_the_goal_sits_at_the_top_of_the_exit_stairs() -> void:
	var exit := _arena().exit_gate().world_rect()
	var steps: Array[Platform] = []
	for child in level.get_children():
		if child is Platform and String(child.name).begins_with("Step"):
			steps.append(child)
	assert_gt(steps.size(), 1, "stairs lead up from the exit")
	steps.sort_custom(func(a: Platform, b: Platform) -> bool: return a.world_rect().position.y > b.world_rect().position.y)
	var below := _floor_top()
	for step in steps:
		var top := step.world_rect().position.y
		assert_gt(step.world_rect().position.x, exit.end.x, "%s is past the exit gate" % step.name)
		assert_gt(below - top, 0.0, "%s goes up" % step.name)
		assert_lte(below - top, 96.0, "%s is a hop up from the one below" % step.name)
		below = top
	var top_step := steps[-1].world_rect()
	var goal := level.goal.global_position
	assert_true(goal.x > top_step.position.x and goal.x < top_step.end.x, "the goal stands on the top step")
	assert_lt(goal.y, top_step.position.y, "on top of it")
	assert_lt(top_step.position.y, _floor_top() - 150.0, "the stairs go well up")


# --- the Hook's reach ---

func test_every_ledge_is_within_down_hook_reach_of_the_floor_below() -> void:
	# From every standing spot not over a lower ledge, Down + Hook catches the guard below him, whether he stands right
	# under it or stopped short of it walking in from the pit's middle (stop_distance), through the ledge underfoot and
	# past everything else, from higher than his helmet.
	var stop := (_guard().tuning as SuperGuardTuning).stop_distance
	var pit := _floor().world_rect()
	var guard_y := _floor_top() - SuperGuard.HALF_HEIGHT
	for ledge in _ledges():
		var strikes := 0
		for spot in _standing_spots(ledge):
			var over := _ledge_over(spot.x)
			var over_lower := over != null and over != ledge and _ledge_top(over) > _ledge_top(ledge)
			var all_caught := true
			for guard_x in [spot.x, spot.x - ledge.wall_side * stop]:
				var guard := Vector2(clampf(guard_x, pit.position.x + 28.0, pit.end.x - 28.0), guard_y)
				var targets: Array[Vector2] = [guard]
				for ring in _rings():
					targets.append(ring.anchor())
				var picked := HookAim.pick(spot, Vector2.DOWN, targets, _tuning().hook_reach, _tuning().hook_cone_degrees)
				if picked != 0 or _blocked(spot, guard, ledge):
					all_caught = false
			if all_caught:
				strikes += 1
				assert_lt(spot.y, guard_y - SuperGuard.HELMET_TOP, "%s: a Hook from it is from above his helmet" % ledge.name)
			elif not over_lower:
				fail_test("%s: Down + Hook from %s misses the guard below" % [ledge.name, spot])
		assert_gte(strikes, 2, "%s has room to strike from" % ledge.name)


func test_every_floor_spot_has_a_ring_in_up_hook_reach_leading_to_a_ledge() -> void:
	# Wherever a Hook strike can leave Hopmaru over the floor (wherever Down + Hook from a ledge catches the guard), Up +
	# Hook catches a ring in plain sight that leads to a ledge. Right under a ledge its own slab hides the rings from
	# below; there the way up is the wall beside it, whose lowest ledge is a wall kick up (see
	# test_under_each_wall_s_lowest_ledge_a_wall_kick_lands_on_it).
	var strikes := _strike_spots()
	assert_gt(strikes.size(), 0, "Hook strikes can land on the floor")
	var open := 0
	for spot in strikes:
		var over := _ledge_over(spot.x)
		if over:
			var lowest := _lowest_on(over.wall_side)
			assert_lte(_floor_top() - _ledge_top(lowest), WALL_KICK_HEIGHT,
				"at %s, under %s, the wall's lowest ledge (%s) is a wall kick up" % [spot, over.name, lowest.name])
			continue
		open += 1
		var ring := _ring_caught_from(spot)
		assert_not_null(ring, "Up + Hook from %s catches a ring" % spot)
		if ring:
			assert_not_null(_ledge_led_to(ring), "from %s the Hook catches %s, which leads to a ledge" % [spot, ring.name])
	assert_gt(open, 0, "some strikes land in the open")


## The floor spots where a Hook strike can land: where the guard, standing on the floor there, is caught by Down + Hook
## from a standing spot on some ledge (in reach and cone, and in sight through that ledge).
func _strike_spots() -> Array[Vector2]:
	var pit := _floor().world_rect()
	var guard_y := _floor_top() - SuperGuard.HALF_HEIGHT
	var strikes: Array[Vector2] = []
	for spot in _floor_spots():
		var guard := Vector2(clampf(spot.x, pit.position.x + 28.0, pit.end.x - 28.0), guard_y)
		var struck := false
		for ledge in _ledges():
			for from in _standing_spots(ledge):
				var picked := HookAim.pick(from, Vector2.DOWN, [guard] as Array[Vector2], _tuning().hook_reach,
					_tuning().hook_cone_degrees)
				if picked == 0 and not _blocked(from, guard, ledge):
					struck = true
					break
			if struck:
				break
		if struck:
			strikes.append(spot)
	return strikes


## The lowest ledge on a wall (-1 left, 1 right).
func _lowest_on(side: int) -> CrackingLedge:
	var lowest: CrackingLedge = null
	for ledge in _ledges():
		if ledge.wall_side == side and (lowest == null or _ledge_top(ledge) > _ledge_top(lowest)):
			lowest = ledge
	return lowest


func test_from_the_floor_a_plain_held_swing_lands_on_a_ledge() -> void:
	# Real input, as a strike leaves him: from every strike spot in the open, bouncing up off the guard, Up + Hook, then
	# holding the way to the ring's ledge (no pumping) and jumping off once past each release angle.
	level.player.learn_skill(&"hook")
	_park_guard()
	var caught := {}
	for spot in _strike_spots():
		if _ledge_over(spot.x):
			continue
		var ring := _ring_caught_from(spot)
		if ring == null:
			continue
		caught[ring] = true
		var toward := float(_ledge_led_to(ring).wall_side)
		for release in RELEASE_DEGREES:
			var landed := await _swing(spot, ring, toward, release)
			assert_true(landed is CrackingLedge, "from %s on %s let go at %.0f deg, he lands on a ledge (on %s)" % [
				spot, ring.name, release, landed.name if landed else "nothing"])
	assert_eq(caught.size(), _rings().size(), "every ring is caught from a strike spot")


## One plain swing from spot: bouncing up as off a strike, Up + Hook; once caught, holds the way toward and jumps off
## past the release angle moving that way. Returns what he lands on, or null.
func _swing(spot: Vector2, ring: HookRing, toward: float, release: float) -> Node:
	_release_all()
	await wait_physics_frames(1)
	var player := level.player
	player.respawn_at(spot)
	player.velocity = Vector2(0.0, -BOUNCE_SPEED)
	_send(&"move_up", true)
	_send(&"hook", true)
	await wait_physics_frames(2)
	_send(&"hook", false)
	if not player.is_swinging() or player.hooked_ring() != ring:
		_release_all()
		await wait_physics_frames(20)
		return null
	_send(&"move_up", false)
	_send(&"move_left" if toward < 0.0 else &"move_right", true)
	var released := false
	for frame in MOVE_FRAMES:
		await wait_physics_frames(1)
		if player.is_swinging():
			var offset := player.global_position - ring.anchor()
			if not released and rad_to_deg(atan2(offset.x * toward, offset.y)) >= release and player.velocity.x * toward > 0.0:
				_send(&"jump", true)
				released = true
		elif released and player.is_on_floor():
			_release_all()
			return player.standing_on()
		elif not released:
			break
	_release_all()
	return null


func test_under_each_wall_s_lowest_ledge_a_wall_kick_lands_on_it() -> void:
	# Under a ledge its slab hides the rings, so Hopmaru jumps at the wall and kicks off it, up through the one-way
	# ledge onto it: the arena keeps its walls climbable for that.
	_park_guard()
	var pit := _floor().world_rect()
	for side in [-1, 1]:
		var ledge := _lowest_on(side)
		var wall_x := pit.position.x if side < 0 else pit.end.x
		var foot := Vector2(wall_x - side * PLAYER_HALF_WIDTH, _floor_top() - STANDING_HEIGHT)
		var landed := await _wall_kick(foot, float(side))
		assert_eq(landed, ledge, "a wall kick at %s lands on %s (on %s)" % [foot, ledge.name, landed.name if landed else "nothing"])


## Stands at the wall's foot, jumps into the wall and kicks off it on touching it. Returns what he lands on, or null.
func _wall_kick(foot: Vector2, wall: float) -> Node:
	_release_all()
	var player := level.player
	player.respawn_at(foot)
	await wait_physics_frames(6)
	_send(&"move_left" if wall < 0.0 else &"move_right", true)
	_send(&"jump", true)
	await wait_physics_frames(2)
	_send(&"jump", false)
	var kicked := false
	for frame in MOVE_FRAMES:
		await wait_physics_frames(1)
		if not kicked and player.wall_side() != 0.0 and player.velocity.y > -200.0:
			_send(&"jump", true)
			kicked = true
		elif kicked and player.is_on_floor():
			_release_all()
			return player.standing_on()
	_release_all()
	return null


# --- the intro and the fight ---

func test_the_intro_shows_his_name_card_then_pans_to_the_cage() -> void:
	level.free()
	level = await _open(false)
	await _enter()
	var card: CanvasItem = level.get_node("HUD/BossCard")
	var camera: Camera2D = _arena().get_node("IntroCamera")
	assert_true(card.visible, "his name card shows first")
	assert_true(camera.is_current())
	assert_false(level.player.controls_enabled, "Hopmaru waits while the intro plays")
	await wait_seconds(_arena().intro_time - 0.15)
	assert_almost_eq(camera.global_position.x, _cage().global_position.x, 2.0, "then the camera shows the cage")
	assert_almost_eq(camera.global_position.y, _cage().global_position.y, 2.0)
	await wait_seconds(0.4)
	assert_true(level.player.controls_enabled, "then the fight is on")
	assert_ne(_guard().brain.state, SuperGuardBrain.State.WAITING)


func test_the_fight_holds_the_whole_pit_on_screen() -> void:
	var camera: Camera2D = level.player.get_node("Camera2D")
	var level_top := camera.limit_top
	var level_bottom := camera.limit_bottom
	await _enter()
	var view := get_viewport().get_visible_rect().size / camera.zoom
	assert_eq(camera.limit_top, _arena().fight_limit_top)
	assert_eq(camera.limit_bottom, _arena().fight_limit_bottom)
	assert_lte(camera.limit_bottom - camera.limit_top, int(view.y), "the pit's whole height shows at once")
	assert_gt(float(camera.limit_bottom), _floor_top() + 40.0, "with room under the floor for the boss bar")
	for ledge in _ledges():
		assert_gt(_ledge_top(ledge), float(camera.limit_top), "%s is in view" % ledge.name)
	for ring in _rings():
		assert_gt(ring.anchor().y, float(camera.limit_top), "%s is in view" % ring.name)
	_chip_to(0)
	await wait_seconds(2.0)
	assert_eq(camera.limit_top, level_top, "the level's camera comes back after the fight")
	assert_eq(camera.limit_bottom, level_bottom)


func test_the_arena_tells_him_which_wall_s_ledge_hopmaru_stands_on() -> void:
	await _enter()
	for ledge in _ledges():
		await _stand_on(ledge)
		assert_eq(_guard()._player_ledge_side, ledge.wall_side, "on %s" % ledge.name)
	level.player.respawn_at(Vector2(_floor().world_rect().get_center().x, _floor_top() - STANDING_HEIGHT))
	await wait_physics_frames(4)
	assert_eq(_guard()._player_ledge_side, 0, "on the floor")


func _breakable_ledge() -> CrackingLedge:
	for ledge in _ledges():
		if not ledge.unbreakable and ledge.wall_side == 1:
			return ledge
	return null


func test_phase_two_charges_crack_then_crumble_the_ledge_under_hopmaru() -> void:
	await _enter()
	var ledge := _breakable_ledge()
	await _stand_on(ledge)
	var stood_y := level.player.global_position.y
	var struck: Array[int] = []
	_guard().wall_struck.connect(func(side: int) -> void: struck.append(side))
	_chip_to(_guard().health.max_hp / 2)
	assert_eq(_guard().brain.phase, 2)
	assert_true(await _wait_until(func() -> bool: return struck.size() >= 1, 8.0), "he charges the wall under Hopmaru")
	assert_eq(struck[0], ledge.wall_side)
	assert_eq(ledge.state(), CrackingLedge.State.CRACKED, "the first charge cracks it")
	assert_true(await _wait_until(func() -> bool: return struck.size() >= 2, 8.0), "and charges again")
	assert_eq(ledge.state(), CrackingLedge.State.CRUMBLED, "the second crumbles it")
	await wait_seconds(CrackingLedge.SHAKE_TIME + 0.4)
	assert_gt(level.player.global_position.y, stood_y + 40.0, "Hopmaru falls with it")


func test_phase_one_charges_break_nothing() -> void:
	await _enter()
	var floor_x := _floor().world_rect().position.x + 200.0
	level.player.respawn_at(Vector2(floor_x, _floor_top() - STANDING_HEIGHT))
	level.player.unhurtable = true
	var struck: Array[int] = []
	_guard().wall_struck.connect(func(side: int) -> void: struck.append(side))
	assert_true(await _wait_until(func() -> bool: return struck.size() >= 1, 8.0), "he charges into a wall")
	for ledge in _ledges():
		assert_eq(ledge.state(), CrackingLedge.State.SOLID, "%s is untouched in phase 1" % ledge.name)


func test_the_highest_ledge_never_breaks() -> void:
	await _enter()
	var top := _highest(_ledges())
	await _stand_on(top)
	var struck: Array[int] = []
	_guard().wall_struck.connect(func(side: int) -> void: struck.append(side))
	_chip_to(_guard().health.max_hp / 2)
	assert_true(await _wait_until(func() -> bool: return struck.size() >= 2, 14.0), "he charges its wall twice")
	assert_eq(struck[0], top.wall_side)
	assert_eq(top.state(), CrackingLedge.State.SOLID, "it shakes, but it never breaks")
	for ledge in _ledges():
		assert_eq(ledge.state(), CrackingLedge.State.SOLID, "nothing breaks while he stands on it: %s" % ledge.name)
	assert_true(level.player.is_on_floor() and level.player.standing_on() == top, "Hopmaru still stands on it")


# --- the win: Kasumi ---

func test_beating_him_frees_kasumi_and_she_follows() -> void:
	await _enter()
	var card: Control = level.get_node("HUD/SkillCard")
	_chip_to(0)
	assert_true(_arena().is_cleared())
	assert_true(await _wait_until(func() -> bool: return _cage().is_open(), 6.0), "the cage drops and opens")
	assert_true(_cage().kasumi().is_following(), "Kasumi follows Hopmaru")
	assert_true(card.visible)
	assert_eq((card.get_node("Title") as Label).text, "Kasumi joins you!")
	assert_false((card.get_node("HowTo") as CanvasItem).visible, "no skill to explain")
	assert_false((card.get_node("Demo") as SkillDemo).is_playing(), "no skill to show")
	assert_false(level.player.controls_enabled, "Hopmaru waits while the card is up")
	assert_eq(Progress.progress.skills().size(), 0, "no skill was learned")
	assert_gt(_cage().global_position.y, _floor_top() - 80.0, "the cage lies on the floor")
	await wait_seconds(_arena().skill_card_time + 0.2)
	assert_false(card.visible)
	assert_true(level.player.controls_enabled)
	var before := _cage().kasumi().global_position
	level.player.respawn_at(_ledge_rect(_ledges()[0]).get_center() - Vector2(0.0, 40.0))
	await wait_seconds(0.8)
	assert_ne(_cage().kasumi().global_position, before, "she goes where Hopmaru goes")


func test_after_freeing_her_the_goal_completes_the_chapter() -> void:
	await _enter()
	_chip_to(0)
	await _wait_until(func() -> bool: return _cage().is_open(), 6.0)
	await wait_seconds(_arena().skill_card_time + 0.2)
	assert_false(_arena().is_closed(_arena().exit_gate()), "the exit gate is open")
	level.player.respawn_at(level.goal.global_position)
	await wait_physics_frames(5)
	assert_true(level.is_complete)
	assert_eq(level.complete_label.text, "Chapter complete!")


func test_a_lost_run_restores_the_arena() -> void:
	await _enter()
	var ledge := _breakable_ledge()
	ledge.strike()
	ledge.strike()
	_chip_to(0)
	await _wait_until(func() -> bool: return _cage().is_open(), 6.0)
	assert_eq(ledge.state(), CrackingLedge.State.CRUMBLED)
	assert_true(_cage().kasumi().is_following())
	level.player.take_hit(level.player.health.max_hp, 1.0)
	await wait_physics_frames(3)
	assert_not_null(fresh, "losing the run reloads the level")
	if fresh == null:
		return
	assert_eq(fresh.notice_label.text, "Run lost - the Super Guard grows stronger")
	for each in _ledges(fresh):
		assert_eq(each.state(), CrackingLedge.State.SOLID, "%s is whole again" % each.name)
	assert_false(_cage(fresh).is_open(), "the cage hangs closed again")
	assert_false(_cage(fresh).kasumi().is_following(), "Kasumi is caged again")
	var guard := _guard(fresh)
	assert_eq(guard.health.max_hp, roundi(16 * 1.1), "he grows stronger")
	await _enter(fresh)
	_chip_to(guard.health.max_hp / 2 + 1, fresh)
	assert_eq(guard.brain.phase, 1)
	_chip_to(guard.health.max_hp / 2, fresh)
	assert_eq(guard.brain.phase, 2, "phase 2 starts at half his raged maximum")
