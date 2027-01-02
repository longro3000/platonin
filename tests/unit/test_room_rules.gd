# ABOUTME: Unit tests for RoomRules, a locked fight room's doors: waiting open, shut once entered, only the entry door
# ABOUTME: open again after he leaves (a pit fall), and every door open for good once the room's last foe is beaten.
extends GutTest

const DOORS := 2

var rules: RoomRules


func before_each() -> void:
	rules = RoomRules.new()


func _shut_doors() -> Array[int]:
	var shut: Array[int] = []
	for i in DOORS:
		if rules.door_shut(i):
			shut.append(i)
	return shut


func test_a_waiting_room_keeps_every_door_open() -> void:
	assert_eq(rules.state, RoomRules.State.WAITING)
	assert_eq(_shut_doors(), [] as Array[int])


func test_entering_shuts_every_door() -> void:
	rules.enter(0)
	assert_eq(rules.state, RoomRules.State.SHUT)
	assert_eq(_shut_doors(), [0, 1] as Array[int])


func test_leaving_a_shut_room_reopens_only_the_entry_door() -> void:
	rules.enter(1)
	rules.leave()
	assert_eq(rules.state, RoomRules.State.REOPENED)
	assert_eq(_shut_doors(), [0] as Array[int], "the entry door (1) is open, the other stays shut")


func test_entering_again_shuts_the_entry_door_again() -> void:
	rules.enter(0)
	rules.leave()
	rules.enter(0)
	assert_eq(rules.state, RoomRules.State.SHUT)
	assert_eq(_shut_doors(), [0, 1] as Array[int])


func test_leaving_a_room_never_entered_changes_nothing() -> void:
	rules.leave()
	assert_eq(rules.state, RoomRules.State.WAITING)


func test_a_foe_beaten_with_others_left_changes_nothing() -> void:
	rules.enter(0)
	rules.foe_beaten(1)
	assert_eq(rules.state, RoomRules.State.SHUT)
	assert_eq(_shut_doors(), [0, 1] as Array[int])


func test_the_last_foe_beaten_opens_every_door_for_good() -> void:
	rules.enter(0)
	rules.foe_beaten(0)
	assert_eq(rules.state, RoomRules.State.CLEARED)
	assert_eq(_shut_doors(), [] as Array[int])
	rules.leave()
	rules.enter(1)
	assert_eq(rules.state, RoomRules.State.CLEARED)
	assert_eq(_shut_doors(), [] as Array[int])


func test_the_last_foe_beaten_after_a_fall_opens_every_door() -> void:
	rules.enter(0)
	rules.leave()
	rules.foe_beaten(0)
	assert_eq(rules.state, RoomRules.State.CLEARED)
	assert_eq(_shut_doors(), [] as Array[int])


func test_a_room_with_no_foes_left_before_entry_is_cleared() -> void:
	rules.foe_beaten(0)
	assert_eq(rules.state, RoomRules.State.CLEARED)
	rules.enter(0)
	assert_eq(rules.state, RoomRules.State.CLEARED)
	assert_eq(_shut_doors(), [] as Array[int])
