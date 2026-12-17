# ABOUTME: Integration tests for lost runs in a level with prison guards: each lost run brings another pack of guards
# ABOUTME: behind the first (up to three packs) that keeps clear of it, the samurai gains no copy, guardless levels don't.
extends GutTest

const GUARD_LEVEL := "res://tests/fixtures/guard_level.tscn"
const MAIN_PATH := "res://scenes/main.tscn"
const PACK_STRIDE := 160.0
## No two living guards ever stand closer than this, whichever packs they belong to.
const MIN_GUARD_GAP := 32.0
## Where Hopmaru stands on the fixture's floor: left of both packs (after one lost run) and in sight of all six guards.
const HOPMARU_SPOT := Vector2(1060, 664)
## Physics frames to watch the packs chase him: about 3s.
const CHASE_FRAMES := 180

var level: Level
var fresh: Level


func before_each() -> void:
	Progress.clear()
	fresh = null
	level = null


func after_each() -> void:
	for node in [level, fresh]:
		if is_instance_valid(node):
			node.free()
	Progress.clear()


func _open(path: String) -> Level:
	var opened: Level = load(path).instantiate()
	add_child(opened)
	opened.restarted.connect(func(next: Level) -> void: _on_restarted(next))
	await wait_physics_frames(4)
	return opened


func _on_restarted(next: Level) -> void:
	fresh = next
	fresh.restarted.connect(func(after: Level) -> void: _on_restarted(after))


func _lose_run(on: Level) -> Level:
	fresh = null
	on.player.take_hit(on.player.health.max_hp, 1.0)
	await wait_physics_frames(3)
	assert_not_null(fresh, "losing the run should restart the level")
	return fresh


## Loses n runs in a row, starting from the level just opened, and leaves the last fresh level in `level`.
func _lose_runs(n: int) -> void:
	for i in n:
		level = await _lose_run(level)
		await wait_physics_frames(4)


func _guards(of: Level) -> Array[PrisonGuard]:
	var found: Array[PrisonGuard] = []
	for child in of.get_children():
		if child is PrisonGuard:
			found.append(child)
	return found


## The level's enemies that are not guards (here, its one samurai).
func _non_guards(of: Level) -> Array[Node]:
	return of.get_children().filter(func(child: Node) -> bool: return child is Enemy and not child is PrisonGuard)


func test_one_lost_run_adds_a_second_pack_behind_the_first() -> void:
	level = await _open(GUARD_LEVEL)
	await _lose_runs(1)
	var guards := _guards(level)
	assert_eq(guards.size(), 6)
	var copy := level.get_node("GuardAPack1") as PrisonGuard
	var original := level.get_node("GuardA") as PrisonGuard
	assert_not_null(copy)
	assert_almost_eq(copy.position.x, original.position.x + PACK_STRIDE, 0.5, "left-facing guards leave it to the right")
	assert_eq(copy.position.y, original.position.y)
	assert_eq(copy.pack, &"cell+1")
	assert_eq(level.get_node("GuardBPack1").pack, &"cell+1")
	assert_eq(level.get_node("GuardCPack1").pack, &"cell+1")
	assert_eq(original.pack, &"cell")


func test_packs_cap_at_three() -> void:
	level = await _open(GUARD_LEVEL)
	await _lose_runs(5)
	assert_eq(_guards(level).size(), 9)
	assert_eq(level.get_node("GuardAPack2").pack, &"cell+2")
	assert_almost_eq(level.get_node("GuardAPack2").position.x, level.get_node("GuardA").position.x + 2.0 * PACK_STRIDE, 0.5)


func test_the_samurai_gains_no_copy_in_a_guard_level() -> void:
	level = await _open(GUARD_LEVEL)
	await _lose_runs(2)
	assert_eq(_non_guards(level).size(), 1)


func test_the_foes_label_counts_extra_packs() -> void:
	level = await _open(GUARD_LEVEL)
	await _lose_runs(1)
	assert_true(level.foes_label.visible)
	assert_eq(level.foes_label.text, "Extra packs: 1 / 2")


func test_the_notice_says_another_pack_joins() -> void:
	level = await _open(GUARD_LEVEL)
	await _lose_runs(1)
	assert_eq(level.notice_label.text, "Run lost - another guard pack joins this level")


func test_a_level_without_guards_keeps_one_extra_foe_per_lost_run() -> void:
	level = await _open(MAIN_PATH)
	var originals := level.get_children().filter(func(child: Node) -> bool: return child is Enemy).size()
	await _lose_runs(1)
	assert_eq(level.get_children().filter(func(child: Node) -> bool: return child is Enemy).size(), originals + 1)
	assert_eq(level.notice_label.text, "Run lost - an extra foe joins this level")
	assert_eq(level.foes_label.text, "Extra foes: 1 / %d" % originals)


func test_extra_packs_take_their_own_turns() -> void:
	level = await _open(GUARD_LEVEL)
	await _lose_runs(1)
	var first := level.get_node("GuardA") as PrisonGuard
	var second := level.get_node("GuardAPack1") as PrisonGuard
	first.brain.state = EnemyBrain.State.WINDUP
	assert_true(GuardPack.may_strike(second.packmates().map(func(mate: PrisonGuard) -> EnemyBrain.State:
		return mate.brain.state)), "pack 2 does not wait on pack 1's turn")
	assert_false(second.packmates().has(first))


func _living_guards(of: Level) -> Array[PrisonGuard]:
	return _guards(of).filter(func(guard: PrisonGuard) -> bool: return not guard.health.is_dead())


## The smallest gap between any two living guards in the level.
func _closest_guards(of: Level) -> float:
	var guards := _living_guards(of)
	var closest := INF
	for i in guards.size():
		for j in range(i + 1, guards.size()):
			closest = minf(closest, guards[i].global_position.distance_to(guards[j].global_position))
	return closest


func _pack(of: Level, pack: StringName) -> Array[PrisonGuard]:
	return _living_guards(of).filter(func(guard: PrisonGuard) -> bool: return guard.pack == pack)


## Watches the level for frames physics frames; returns the smallest gap seen between two living guards, and counts in
## struck how many of those frames a guard of the given pack was winding up or thrusting.
func _watch(of: Level, frames: int, striker_pack: StringName, struck: Array[int]) -> float:
	var closest := INF
	for frame in frames:
		await wait_physics_frames(1)
		closest = minf(closest, _closest_guards(of))
		for guard in _pack(of, striker_pack):
			if guard.brain.state in [EnemyBrain.State.WINDUP, EnemyBrain.State.ATTACK]:
				struck[0] += 1
				break
	return closest


func test_a_second_pack_chasing_hopmaru_keeps_clear_of_the_first() -> void:
	level = await _open(GUARD_LEVEL)
	await _lose_runs(1)
	level.player.unhurtable = true
	level.player.global_position = HOPMARU_SPOT
	var second_front := level.get_node("GuardAPack1") as PrisonGuard
	var second_start := second_front.global_position.x
	var struck: Array[int] = [0]
	var closest := await _watch(level, CHASE_FRAMES, &"cell+1", struck)
	assert_lt(second_front.global_position.x, second_start - 60.0, "the second pack chases Hopmaru")
	assert_gte(closest, MIN_GUARD_GAP, "no guard walks into a guard of the other pack")
	# The first pack falls; the second closes in and strikes, still keeping its spacing.
	for guard in _pack(level, &"cell"):
		guard.take_hit(guard.health.max_hp, 1.0)
	closest = minf(closest, await _watch(level, CHASE_FRAMES, &"cell+1", struck))
	assert_gt(struck[0], 0, "a guard of the second pack winds up or thrusts at Hopmaru")
	assert_gte(closest, MIN_GUARD_GAP, "the second pack keeps its spacing as it closes in")
	assert_eq(level.player.global_position.x, HOPMARU_SPOT.x, "Hopmaru stood his ground throughout")


func test_a_guard_on_another_floor_does_not_stop_a_guard_walking_below_him() -> void:
	level = await _open(GUARD_LEVEL)
	await _lose_runs(1)
	var walker := level.get_node("GuardA") as PrisonGuard
	var other := level.get_node("GuardAPack1") as PrisonGuard
	other.global_position = walker.global_position + Vector2(-20.0, -160.0)
	assert_false(walker._path_blocked(-1.0), "a guard a floor above does not block his way")
	other.global_position = walker.global_position + Vector2(-20.0, 0.0)
	assert_true(walker._path_blocked(-1.0), "a guard of another pack just ahead on his floor does")
