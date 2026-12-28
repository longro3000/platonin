# ABOUTME: Integration tests for 4-8, the Super Guard's pit: plinths keep him out from under the ledges, only a Hook from a
# ABOUTME: ledge strikes him, rings fit the Hook's reach, phase 2 crumbles ledges, beating him frees Kasumi, a lost run resets it.
extends GutTest

const LEVEL_PATH := "res://scenes/levels/level_4_8.tscn"
const CHAPTER_FOUR_PATH := "res://resources/chapter_4.tres"
const ACTIONS := ["move_left", "move_right", "move_up", "move_down", "jump", "dash", "slash", "throw", "hook"]
## Hopmaru's center stands this far above what he stands on, and his body reaches this far either side of it.
const STANDING_HEIGHT := 16.0
const PLAYER_HALF_WIDTH := 16.0
## Standing spots on a ledge are this far apart. The floor is swept every pixel the guard can stand on.
const LEDGE_STEP := 8.0
## A plain held swing (no pumping) is let go this far past straight down, toward its ledge.
const RELEASE_ANGLE := 25.0
## Up + Hook comes this many frames into a strike's bounce.
const BOUNCE_DELAY := 1
## After a strike lands him, Up + Hook comes this many frames after the jump: pad style (jump, then Up + Hook) midway up
## the jump, keyboard style (Up and jump together, then Hook) on the jump's own frame. These are samples: the e2e Hook
## loop (tests/e2e/super_guard_hook_loop.gd) sweeps every strike, every bounce delay, every release angle and every
## press frame of the jump.
const PAD_FRAME := 10
const KEY_FRAME := 0
## Frames a catch may take after Up + Hook.
const CATCH_FRAMES := 20
## The aims a Hook from the top of a jump is tried with: none (the way he faces), from the side (holding toward the
## guard) and Down.
const JUMP_HOOK_AIMS: Array[StringName] = [&"", &"side", &"move_down"]
const JUMP_HOOK_AIM_NAMES := {&"": "the Hook with no aim", &"side": "a side Hook", &"move_down": "Down + Hook"}
## How far out from where Hopmaru jumps the guard stands for a Down + Hook from the jump's top, and for a Hook aimed
## the way he faces: each in the Hook's reach and cone from there.
const DOWN_HOOK_GAP := 60.0
const SIDE_HOOK_GAP := 160.0
## Frames a swing or a jump may take before it has failed.
const MOVE_FRAMES := 240
## How far out from a plinth's face a jump from the floor beside it starts.
const BESIDE_GAP := 4.0

var level: Level
var fresh: Level
## The strike spots' x values, swept once per script (the pit's geometry is the same in every test): with every ledge
## standing, and with only the never-breaking ledge left.
var _strikes_whole: Array[float] = []
var _strikes_last_ledge: Array[float] = []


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


## The ledges not crumbled away.
func _standing_ledges(of: Level = level) -> Array[CrackingLedge]:
	var found: Array[CrackingLedge] = []
	for ledge in _ledges(of):
		if ledge.state() != CrackingLedge.State.CRUMBLED:
			found.append(ledge)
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


## Every solid rect the Hook's sight is stopped by: the level's rock, the arena's gates, and its standing ledges but
## `except`.
func _solids(except: CrackingLedge = null) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for child in level.get_children():
		if child is Platform:
			rects.append((child as Platform).world_rect())
	for gate in [_arena().entry_gate(), _arena().exit_gate()]:
		rects.append(gate.world_rect())
	for ledge in _standing_ledges():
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


## Half his body's width (his collision box).
func _guard_half_width() -> float:
	return ((_guard().get_node("CollisionShape2D") as CollisionShape2D).shape as RectangleShape2D).size.x / 2.0


## The low plinth at a wall's foot (-1 left, 1 right), under that wall's ledges.
func _plinth(side: int) -> Platform:
	return level.get_node("PlinthLeft" if side < 0 else "PlinthRight") as Platform


## The x values his middle can reach on the pit's floor: between the plinths at the walls' feet.
func _guard_floor() -> Vector2:
	return Vector2(_plinth(-1).world_rect().end.x + _guard_half_width(),
		_plinth(1).world_rect().position.x - _guard_half_width())


## Where the guard stands with his middle at x.
func _guard_at(x: float) -> Vector2:
	return Vector2(x, _floor_top() - SuperGuard.HALF_HEIGHT)


## The ledge over a floor x (its slab right above), lowest first, or null.
func _ledge_over(x: float) -> CrackingLedge:
	var lowest: CrackingLedge = null
	for ledge in _standing_ledges():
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


# --- the plinths and the Hook's reach ---

func test_low_plinths_keep_him_out_from_under_every_ledge() -> void:
	# A low plinth stands at each wall's foot, under that wall's ledges, so his middle never gets under a ledge and a
	# Hook strike never leaves Hopmaru under a slab that hides the rings.
	var reach := _guard_floor()
	for side in [-1, 1]:
		var plinth := _plinth(side).world_rect()
		assert_almost_eq(plinth.end.y, _floor_top(), 0.5, "%s stands on the floor" % _plinth(side).name)
		assert_lte(plinth.size.y, 16.0, "%s is low" % _plinth(side).name)
	for ledge in _ledges():
		var rect := _ledge_rect(ledge)
		assert_true(reach.x > rect.end.x or reach.y < rect.position.x, "%s is not over the floor he walks" % ledge.name)
	# Live: wherever Hopmaru stands at a wall's foot, the guard's charge stops at that wall's plinth.
	await _enter()
	level.player.unhurtable = true
	for side in [-1, 1]:
		var plinth := _plinth(side).world_rect()
		var foot_x := plinth.position.x + PLAYER_HALF_WIDTH if side < 0 else plinth.end.x - PLAYER_HALF_WIDTH
		level.player.respawn_at(Vector2(foot_x, plinth.position.y - STANDING_HEIGHT))
		var struck: Array[int] = []
		var count := func(wall: int) -> void: struck.append(wall)
		_guard().wall_struck.connect(count)
		assert_true(await _wait_until(func() -> bool: return struck.size() >= 1, 10.0), "he charges the wall Hopmaru stands by")
		_guard().wall_struck.disconnect(count)
		var stopped := _guard().global_position.x
		assert_almost_eq(stopped, reach.x if side < 0 else reach.y, 2.0, "his charge stops at %s" % _plinth(side).name)
		assert_null(_ledge_over(stopped), "not under a ledge")


func test_no_ledge_is_a_plain_jump_up_from_the_floor_or_a_plinth() -> void:
	# The floor is his and the way up is the Hook: a held jump from the plinth under each ledge, or from the floor beside
	# a plinth, straight up or toward the wall, comes back down without landing on a ledge.
	_park_guard()
	var froms: Array[Vector2] = []
	var walls: Array[float] = []
	for ledge in _ledges():
		var plinth := _plinth(ledge.wall_side).world_rect()
		var x := clampf(_ledge_rect(ledge).get_center().x, plinth.position.x + PLAYER_HALF_WIDTH,
			plinth.end.x - PLAYER_HALF_WIDTH)
		froms.append(Vector2(x, plinth.position.y - STANDING_HEIGHT))
		walls.append(float(ledge.wall_side))
	for side in [-1, 1]:
		# A little way out from the plinth: a body spawned exactly flush with its face can catch on its top corner.
		var plinth := _plinth(side).world_rect()
		var gap := PLAYER_HALF_WIDTH + BESIDE_GAP
		var x := plinth.end.x + gap if side < 0 else plinth.position.x - gap
		froms.append(Vector2(x, _floor_top() - STANDING_HEIGHT))
		walls.append(float(side))
	for i in froms.size():
		for hold in [0.0, walls[i]]:
			var landed := await _jump(froms[i], hold)
			assert_not_null(landed, "a jump from %s comes back down" % froms[i])
			assert_false(landed is CrackingLedge, "a jump from %s (holding %d) lands on %s" % [
				froms[i], hold, landed.name if landed else "nothing"])


## A held jump from `from`, holding `hold` (-1 left, 1 right, 0 neither). Returns what he lands on, or null.
func _jump(from: Vector2, hold: float) -> Node:
	_release_all()
	var player := level.player
	player.respawn_at(from)
	await wait_physics_frames(6)
	if hold != 0.0:
		_send(&"move_left" if hold < 0.0 else &"move_right", true)
	_send(&"jump", true)
	for frame in MOVE_FRAMES:
		await wait_physics_frames(1)
		if frame > 4 and player.is_on_floor():
			_release_all()
			return player.standing_on()
	_release_all()
	return null


func test_every_ledge_is_within_down_hook_reach_of_the_floor_below() -> void:
	# From every standing spot not over a lower ledge, Down + Hook catches the guard below him, whether he stands as near
	# as he gets (his wall's step stops him) or stopped short walking in from the pit's middle (stop_distance), through
	# the ledge underfoot and past everything else, from higher than his helmet.
	var stop := (_guard().tuning as SuperGuardTuning).stop_distance
	var reach := _guard_floor()
	var guard_y := _floor_top() - SuperGuard.HALF_HEIGHT
	for ledge in _ledges():
		var strikes := 0
		for spot in _standing_spots(ledge):
			var over := _ledge_over(spot.x)
			var over_lower := over != null and over != ledge and _ledge_top(over) > _ledge_top(ledge)
			var all_caught := true
			for guard_x in [spot.x, spot.x - ledge.wall_side * stop]:
				var guard := _guard_at(clampf(guard_x, reach.x, reach.y))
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


# --- only a Hook thrown from a ledge strikes him ---

func test_a_real_down_hook_from_every_ledge_standing_spot_strikes_him() -> void:
	# From every standing spot on every ledge whose Down + Hook catches the guard below it (in reach, in the cone and in
	# sight through the ledge underfoot), a real Down + Hook strikes him for the Hook strike's 2.
	level.player.learn_skill(&"hook")
	await _hold_still_for_strikes()
	var reach := _guard_floor()
	for ledge in _ledges():
		var strikes := 0
		for spot in _standing_spots(ledge):
			var x := clampf(spot.x, reach.x, reach.y)
			if _striking_spot_on(ledge, spot, _guard_at(x)):
				var hp := _guard().health.hp
				assert_true(await _real_strike({"x": x, "from": spot}), "Down + Hook from %s on %s strikes him at x=%d" % [
					spot, ledge.name, x])
				assert_eq(hp - _guard().health.hp, level.player.combat.hook_strike_damage, "for the Hook strike's damage")
				strikes += 1
		assert_gte(strikes, 2, "%s has room to strike from" % ledge.name)


func test_a_hook_from_the_top_of_a_jump_off_the_floor_or_a_plinth_is_blocked() -> void:
	# Only a Hook thrown from a ledge strikes him. A full jump from the floor or from either plinth, then the Hook at the
	# jump's top, with no aim, aimed at him from the side, or aimed Down, pulls Hopmaru onto him and is blocked: his
	# health stays, and his guard flashes.
	level.player.learn_skill(&"hook")
	await _hold_still_for_strikes()
	var middle := _floor().world_rect().get_center().x
	var froms := {
		"the floor": Vector2(middle - 100.0, _floor_top() - STANDING_HEIGHT),
	}
	for side in [-1, 1]:
		var plinth := _plinth(side).world_rect()
		var edge := plinth.end.x - PLAYER_HALF_WIDTH if side < 0 else plinth.position.x + PLAYER_HALF_WIDTH
		froms[String(_plinth(side).name)] = Vector2(edge, plinth.position.y - STANDING_HEIGHT)
	for label in froms:
		var from: Vector2 = froms[label]
		var toward := signf(middle - from.x)
		for aim in JUMP_HOOK_AIMS:
			var gap := DOWN_HOOK_GAP if aim == &"move_down" else SIDE_HOOK_GAP
			var result := await _jump_hook(from, from.x + toward * gap, toward, aim)
			var how := "a jump from %s, then %s at its top" % [label, JUMP_HOOK_AIM_NAMES[aim]]
			assert_true(result["hooked"], "%s: the Hook catches him" % how)
			assert_eq(result["damage"], 0, "%s: no damage" % how)
			assert_gt(result["flash"], 0.0, "%s: his guard flashes" % how)


## Whether Down + Hook from spot, standing on ledge, catches the guard standing at guard: in reach and in the cone
## ahead of every ring, and in sight past everything but ledge.
func _striking_spot_on(ledge: CrackingLedge, spot: Vector2, guard: Vector2) -> bool:
	var targets: Array[Vector2] = [guard]
	for ring in _rings():
		targets.append(ring.anchor())
	var picked := HookAim.pick(spot, Vector2.DOWN, targets, _tuning().hook_reach, _tuning().hook_cone_degrees)
	return picked == 0 and not _blocked(spot, guard, ledge)


## Stands Hopmaru at from facing toward (-1 left, 1 right), the guard at guard_x, and jumps full height; at the jump's
## top he presses the Hook aimed with aim (see JUMP_HOOK_AIMS). Returns {"hooked": the Hook caught him, "damage": the
## hearts he lost, "flash": his guard's brightest block flash}.
func _jump_hook(from: Vector2, guard_x: float, toward: float, aim: StringName) -> Dictionary:
	_release_all()
	var player := level.player
	_guard().global_position = _guard_at(guard_x)
	player.respawn_at(from)
	await wait_physics_frames(6)
	var toward_action := &"move_left" if toward < 0.0 else &"move_right"
	_send(toward_action, true)
	await wait_physics_frames(1)
	_send(toward_action, false)
	await _wait_until(func() -> bool: return player.is_on_floor() and _aura().flash_amount() == 0.0, 1.0)
	var hp := _guard().health.hp
	var hooks := [0]
	var count := func() -> void: hooks[0] += 1
	player.hooked.connect(count)
	_send(&"jump", true)
	await wait_physics_frames(2)
	await _wait_until(func() -> bool: return player.velocity.y >= 0.0, 1.0)
	if aim == &"side":
		_send(toward_action, true)
	elif aim != &"":
		_send(aim, true)
	_send(&"hook", true)
	var flash := 0.0
	for frame in CATCH_FRAMES + 40:
		await wait_physics_frames(1)
		flash = maxf(flash, _aura().flash_amount())
	player.hooked.disconnect(count)
	_release_all()
	return {"hooked": hooks[0] == 1, "damage": hp - _guard().health.hp, "flash": flash}


func _aura() -> GuardAura:
	return _guard().get_node("GuardAura") as GuardAura


func test_every_real_strike_leaves_him_out_from_under_the_ledges_with_a_ring_in_reach() -> void:
	# Real Down + Hook strikes from the ledges onto the guard at both ends of where they can catch him by each wall:
	# each bounce lands Hopmaru out from under the ledges, and Up + Hook in the bounce and a plain held swing land him on
	# a ledge, and every ring is caught. (The e2e Hook loop sweeps every strike's bounce swing.)
	level.player.learn_skill(&"hook")
	await _hold_still_for_strikes()
	var caught := {}
	for strike in _strike_samples():
		var landing := await _real_strike_landing(strike)
		assert_false(landing.is_empty(), "a strike from %s onto the guard at x=%d lands" % [strike["from"], strike["x"]])
		if landing.is_empty():
			continue
		assert_null(_ledge_over(landing["at"].x), "the strike onto x=%d lands him at %s, out from under the ledges" % [
			strike["x"], landing["at"]])
		var result := await _bounce_swing(strike, BOUNCE_DELAY, RELEASE_ANGLE)
		caught[result["ring"]] = true
		assert_true(result["on"] is CrackingLedge,
			"strike onto x=%d, Up + Hook %d frames into the bounce, let go at %.0f deg: lands on a ledge (%s)" % [
			strike["x"], BOUNCE_DELAY, RELEASE_ANGLE, _named(result["on"])])
	caught.erase(null)
	assert_eq(caught.size(), _rings().size(), "every ring is caught in a strike's bounce")


func test_after_a_real_strike_lands_him_jump_then_up_hook_swings_him_to_a_ledge() -> void:
	# Where each of those strikes lands him, a jump then Up + Hook catches a ring and a plain held swing lands him on a
	# ledge, pad style (jump, then Up + Hook) and keyboard style (Up and jump together, then Hook). (The e2e Hook loop
	# sweeps every press frame from every landing spot.)
	level.player.learn_skill(&"hook")
	await _hold_still_for_strikes()
	for strike in _strike_samples():
		for keyboard in [false, true]:
			var frame := KEY_FRAME if keyboard else PAD_FRAME
			var landed := await _landed_swing(strike, frame, keyboard, RELEASE_ANGLE)
			assert_true(landed is CrackingLedge,
				"strike onto x=%d, landed, then %s %d frames after the jump, let go at %.0f deg: lands on a ledge (%s)" % [
				strike["x"], "keyboard" if keyboard else "pad", frame, RELEASE_ANGLE, _named(landed)])


func test_in_phase_two_the_never_breaking_ledge_stands_and_a_swing_reaches_it() -> void:
	# With every breakable ledge crumbled away in phase 2, the highest ledge still stands, and from real strikes off it at
	# both ends of its reach, Up + Hook in the bounce and the jump then Up + Hook after landing swing him back onto it.
	level.player.learn_skill(&"hook")
	await _enter()
	_chip_to(_guard().health.max_hp / 2)
	assert_eq(_guard().brain.phase, 2)
	await _hold_still_for_strikes()
	for ledge in _ledges():
		ledge.strike()
		ledge.strike()
	await wait_seconds(CrackingLedge.SHAKE_TIME + 0.2)
	var top := _highest(_ledges())
	assert_eq(_standing_ledges(), [top] as Array[CrackingLedge], "only the highest ledge is left")
	var samples := _strike_samples()
	assert_gt(samples.size(), 0, "Down + Hook from it still reaches the floor")
	for strike in samples:
		var result := await _bounce_swing(strike, BOUNCE_DELAY, RELEASE_ANGLE)
		assert_eq(result["on"], top, "strike onto x=%d, Up + Hook in the bounce, let go at %.0f deg: lands on %s (%s)" % [
			strike["x"], RELEASE_ANGLE, top.name, _named(result["on"])])
		for keyboard in [false, true]:
			var frame := KEY_FRAME if keyboard else PAD_FRAME
			var landed := await _landed_swing(strike, frame, keyboard, RELEASE_ANGLE)
			assert_eq(landed, top, "strike onto x=%d, landed, then %s %d frames after the jump, let go at %.0f deg: lands on %s (%s)" % [
				strike["x"], "keyboard" if keyboard else "pad", frame, RELEASE_ANGLE, top.name, _named(landed)])


## The guard x values, every pixel he can stand on, where a Hook strike can land: Down + Hook from a standing spot on a
## standing ledge catches him there (in reach and cone, and in sight through that ledge). Swept once and kept for the
## whole pit, and once for the never-breaking ledge alone.
func _strike_xs() -> Array[float]:
	var kept := _strikes_last_ledge if _standing_ledges().size() == 1 else _strikes_whole
	if not kept.is_empty():
		return kept
	var reach := _guard_floor()
	var x := ceilf(reach.x)
	while x <= reach.y:
		if _striking_spot(_guard_at(x)) != Vector2.INF:
			kept.append(x)
		x += 1.0
	return kept


## A standing spot on a standing ledge from which Down + Hook catches the guard standing at guard, or Vector2.INF.
func _striking_spot(guard: Vector2) -> Vector2:
	var targets: Array[Vector2] = [guard]
	for ledge in _standing_ledges():
		for from in _standing_spots(ledge):
			var picked := HookAim.pick(from, Vector2.DOWN, targets, _tuning().hook_reach, _tuning().hook_cone_degrees)
			if picked == 0 and not _blocked(from, guard, ledge):
				return from
	return Vector2.INF


## The strikes the swing tests make: onto the guard at both ends of where a strike can catch him by each wall, each
## from a ledge spot that reaches him there. {"x": his middle, "from": Hopmaru's spot}.
func _strike_samples() -> Array[Dictionary]:
	var middle := _floor().world_rect().get_center().x
	var samples: Array[Dictionary] = []
	for side in [-1, 1]:
		var xs := _strike_xs().filter(func(x: float) -> bool: return signf(x - middle) == side)
		if xs.is_empty():
			continue
		for x in [xs.min(), xs.max()]:
			samples.append({"x": x, "from": _striking_spot(_guard_at(x))})
	return samples


## Starts the fight and holds the guard where each strike puts him, unbeatable, with Hopmaru unhurtable, so every
## strike meets him there.
func _hold_still_for_strikes() -> void:
	if not _arena().has_started():
		await _enter()
	_guard().set_physics_process(false)
	_guard().health = Health.new(1000000)
	level.player.unhurtable = true


## A real Down + Hook from strike["from"] onto the guard standing at strike["x"]. True once it struck him.
func _real_strike(strike: Dictionary) -> bool:
	_release_all()
	await wait_physics_frames(2)
	_guard().global_position = _guard_at(strike["x"])
	level.player.respawn_at(strike["from"])
	await wait_physics_frames(6)
	var hp := _guard().health.hp
	_send(&"move_down", true)
	_send(&"hook", true)
	var struck := await _wait_until(func() -> bool: return _guard().health.hp < hp, 1.0)
	_release_all()
	return struck


## Makes a real strike and waits for its bounce to land. Returns {"at": where he stands, "on": what on}, or {}.
func _real_strike_landing(strike: Dictionary) -> Dictionary:
	if not await _real_strike(strike):
		return {}
	if not await _wait_until(func() -> bool: return level.player.is_on_floor(), 2.0):
		return {}
	return {"at": level.player.global_position, "on": level.player.standing_on()}


## Makes a real strike, presses Up + Hook delay frames into the bounce and swings. Returns {"ring": the ring caught or
## null, "on": what he lands on or null}.
func _bounce_swing(strike: Dictionary, delay: int, release: float) -> Dictionary:
	if not await _real_strike(strike):
		return {"ring": null, "on": null}
	await wait_physics_frames(delay)
	_send(&"move_up", true)
	_send(&"hook", true)
	return await _swing(release)


## Makes a real strike, waits to land, jumps, and presses Up + Hook frame frames later: pad style (jump, then Up +
## Hook) or keyboard style (Up and jump together, then Hook). Swings, and returns what he lands on, or null.
func _landed_swing(strike: Dictionary, frame: int, keyboard: bool, release: float) -> Node:
	if (await _real_strike_landing(strike)).is_empty():
		return null
	_send(&"jump", true)
	if keyboard:
		_send(&"move_up", true)
	if frame > 0:
		await wait_physics_frames(frame)
	_send(&"move_up", true)
	_send(&"hook", true)
	return (await _swing(release))["on"]


## With Up + Hook pressed: once caught, holds the way to the ring's ledge and jumps off past the release angle moving
## that way. A swing that carries him onto a ledge before that lets go there, which counts as landing on it. Returns
## {"ring": the ring caught or null, "on": what he lands on or null}.
func _swing(release: float) -> Dictionary:
	var player := level.player
	var caught := await _wait_until(func() -> bool: return player.is_swinging(), CATCH_FRAMES / 60.0)
	_send(&"hook", false)
	_send(&"jump", false)
	if not caught:
		_release_all()
		await wait_physics_frames(30)
		return {"ring": null, "on": null}
	var ring := player.hooked_ring()
	var toward := -1.0 if ring.anchor().x < _floor().world_rect().get_center().x else 1.0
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
		elif player.is_on_floor():
			_release_all()
			return {"ring": ring, "on": player.standing_on()}
	_release_all()
	return {"ring": ring, "on": null}


func _named(node: Node) -> String:
	return String(node.name) if node else "nothing"


# --- the intro and the fight ---

func test_the_intro_shows_his_name_card_then_pans_to_the_cage() -> void:
	# The pit's whole height is always on screen, so the intro's pans are sideways: to him, then to the cage.
	level.free()
	level = await _open(false)
	await _enter()
	var card: CanvasItem = level.get_node("HUD/BossCard")
	var camera: Camera2D = _arena().get_node("IntroCamera")
	var view := get_viewport().get_visible_rect().size / camera.zoom
	assert_true(card.visible, "his name card shows first")
	assert_true(camera.is_current())
	assert_false(level.player.controls_enabled, "Hopmaru waits while the intro plays")
	await wait_seconds(_arena().cage_look_time - 0.15)
	var on_him := camera.get_screen_center_position()
	assert_true(card.visible, "his card stays up while the camera is on him")
	assert_almost_eq(on_him.x, _centre_x_toward(camera, view, _guard().global_position.x), 2.0, "the camera is on him")
	await wait_seconds(_arena().intro_time - _arena().cage_look_time)
	var on_cage := camera.get_screen_center_position()
	assert_false(card.visible, "his card is gone")
	assert_almost_eq(on_cage.x, _cage().global_position.x, 2.0, "then the camera turns to the cage")
	assert_gt(absf(on_cage.x - on_him.x), 100.0, "a pan the player sees")
	assert_true(Rect2(on_cage - view / 2.0, view).has_point(_cage().global_position), "the cage is on screen")
	await wait_seconds(0.4)
	assert_true(level.player.controls_enabled, "then the fight is on")
	assert_ne(_guard().brain.state, SuperGuardBrain.State.WAITING)


## The screen's middle x a camera looking at x shows, held inside its limits.
func _centre_x_toward(camera: Camera2D, view: Vector2, x: float) -> float:
	return clampf(x, camera.limit_left + view.x / 2.0, camera.limit_right - view.x / 2.0)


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
		assert_eq(_guard().player_ledge_side(), ledge.wall_side, "on %s" % ledge.name)
	level.player.respawn_at(Vector2(_floor().world_rect().get_center().x, _floor_top() - STANDING_HEIGHT))
	await wait_physics_frames(4)
	assert_eq(_guard().player_ledge_side(), 0, "on the floor")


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
