# ABOUTME: Integration tests for lost runs in a level with prison guards: each lost run brings another pack of guards
# ABOUTME: behind the first (up to three packs), the samurai gains no copy, and a guardless level keeps its old rule.
extends GutTest

const GUARD_LEVEL := "res://tests/fixtures/guard_level.tscn"
const MAIN_PATH := "res://scenes/main.tscn"
const PACK_STRIDE := 160.0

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
