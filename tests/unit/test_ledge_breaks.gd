# ABOUTME: Unit tests for LedgeBreaks.pick, which chooses the arena ledge a Super Guard charge into a wall strikes.
# ABOUTME: Hopmaru's own ledge goes first, then the lowest-index intact breakable one on that side, else none.
extends GutTest

const SOLID := CrackingLedge.State.SOLID
const CRACKED := CrackingLedge.State.CRACKED
const CRUMBLED := CrackingLedge.State.CRUMBLED


func _pick(sides: Array[int], states: Array[int], unbreakable: Array[bool], struck: int, mine: int) -> int:
	return LedgeBreaks.pick(sides, states, unbreakable, struck, mine)


func test_picks_hopmarus_ledge_on_the_struck_side() -> void:
	var sides: Array[int] = [-1, 1, 1]
	var states: Array[int] = [SOLID, SOLID, SOLID]
	var unbreakable: Array[bool] = [false, false, false]
	assert_eq(_pick(sides, states, unbreakable, 1, 2), 2)


func test_picks_another_intact_ledge_when_he_is_elsewhere() -> void:
	var sides: Array[int] = [-1, 1, 1]
	var states: Array[int] = [SOLID, SOLID, CRACKED]
	var unbreakable: Array[bool] = [false, false, false]
	assert_eq(_pick(sides, states, unbreakable, 1, 0), 1, "his ledge is on the other wall")
	assert_eq(_pick(sides, states, unbreakable, 1, -1), 1, "he is on no ledge")


func test_never_picks_a_crumbled_ledge() -> void:
	var sides: Array[int] = [1, 1]
	var states: Array[int] = [CRUMBLED, CRACKED]
	var unbreakable: Array[bool] = [false, false]
	assert_eq(_pick(sides, states, unbreakable, 1, 0), 1, "he stands on a crumbled one")
	assert_eq(_pick(sides, states, unbreakable, 1, -1), 1)


func test_skips_unbreakable_ledges() -> void:
	var sides: Array[int] = [1, 1]
	var states: Array[int] = [SOLID, SOLID]
	var unbreakable: Array[bool] = [true, false]
	assert_eq(_pick(sides, states, unbreakable, 1, 0), 1)


func test_returns_minus_one_when_nothing_breakable_is_left() -> void:
	var sides: Array[int] = [1, 1, -1]
	var states: Array[int] = [CRUMBLED, SOLID, SOLID]
	var unbreakable: Array[bool] = [false, true, false]
	assert_eq(_pick(sides, states, unbreakable, 1, -1), -1)
	assert_eq(_pick([] as Array[int], [] as Array[int], [] as Array[bool], 1, -1), -1)
