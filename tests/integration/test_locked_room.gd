# ABOUTME: Integration tests for locked fight rooms on the locked room fixture: walking in slides both doors shut, a shut
# ABOUTME: door stops everything, beating the pack opens them, a pit fall comes back outside, and Kasumi trips nothing.
extends GutTest

const FixtureScene := preload("res://tests/fixtures/locked_room.tscn")
const SamuraiScene := preload("res://scenes/samurai.tscn")
const ACTIONS := ["move_left", "move_right", "move_up", "move_down", "jump", "dash", "throw", "hook"]
## The fixture's one room span: from just past the left door to just short of the right one, roof to floor.
const SPAN := Rect2(464, 444, 1136, 256)
const ON_FLOOR_Y := 684.0
## Physics frames to wait at most for something to happen, so a stuck room fails the test instead of hanging it.
const MAX_FRAMES := 240

var level: Level
var room: LockedRoom
var door_left: SlidingDoor
var door_right: SlidingDoor
var guard_a: PrisonGuard
var guard_b: PrisonGuard


func before_each() -> void:
	Progress.clear()
	level = null


func after_each() -> void:
	for action in ACTIONS:
		Input.action_release(action)
	if is_instance_valid(level):
		level.free()
	for group in ["damage_numbers", "hit_sparks", "shurikens", "dash_shadows"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()
	Progress.clear()


func _open() -> void:
	level = FixtureScene.instantiate()
	add_child(level)
	room = level.get_node("Room")
	door_left = level.get_node("DoorLeft")
	door_right = level.get_node("DoorRight")
	guard_a = level.get_node("GuardA")
	guard_b = level.get_node("GuardB")
	await wait_physics_frames(3)


func _send(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(action: StringName) -> void:
	_send(action, true)
	await wait_physics_frames(1)
	_send(action, false)
	await wait_physics_frames(1)


## Holds Right until check() holds (at most MAX_FRAMES), then lets go; returns whether it held.
func _walk_right_until(check: Callable) -> bool:
	Input.action_press(&"move_right")
	for i in MAX_FRAMES:
		if check.call():
			break
		await wait_physics_frames(1)
	Input.action_release(&"move_right")
	return check.call()


## Walks Hopmaru from the spawn into the room until it shuts, then lets him come to a stop.
func _walk_in() -> void:
	var shut := await _walk_right_until(func() -> bool: return room.rules().state == RoomRules.State.SHUT)
	assert_true(shut, "walking in shuts the room")
	await wait_physics_frames(20)


func _beat(guard: PrisonGuard) -> void:
	guard.take_hit(guard.health.hp, 1.0)


func _wait_for_the_slide() -> void:
	await wait_seconds(SlidingDoor.SLIDE_TIME + 0.1)


func _blocks(door: SlidingDoor) -> bool:
	return not door.get_node("CollisionShape2D").disabled


## Waits until Hopmaru has lost a heart to a pit; returns whether he did.
func _until_a_fall() -> bool:
	for i in MAX_FRAMES:
		if level.player.health.hp < level.player.health.max_hp:
			return true
		await wait_physics_frames(1)
	return false


func _drop_into_the_pit_below() -> void:
	level.player.global_position = Vector2(level.player.global_position.x, level.kill_y + 40.0)
	await wait_physics_frames(3)


func test_a_fresh_level_has_every_room_waiting() -> void:
	await _open()
	assert_eq(room.rules().state, RoomRules.State.WAITING)
	for door: SlidingDoor in [door_left, door_right]:
		assert_false(door.is_shut(), "%s starts open" % door.name)
		assert_false(_blocks(door), "%s lets everyone through" % door.name)
	assert_true(room.is_in_group(LockedRoom.GROUP))
	assert_eq(room.no_safe_ground(), [SPAN])


func test_a_foot_in_the_doorway_shuts_nothing() -> void:
	await _open()
	level.player.respawn_at(Vector2(SPAN.position.x, ON_FLOOR_Y))
	await wait_physics_frames(10)
	assert_eq(room.rules().state, RoomRules.State.WAITING, "half of him is still in the doorway")
	assert_false(door_left.is_shut())


func test_walking_in_shuts_both_doors_behind_and_ahead() -> void:
	await _open()
	watch_signals(door_left)
	watch_signals(door_right)
	await _walk_in()
	assert_true(door_left.is_shut(), "the door behind him")
	assert_true(door_right.is_shut(), "the door ahead of him")
	await _wait_for_the_slide()
	for door: SlidingDoor in [door_left, door_right]:
		assert_true(_blocks(door), "%s is solid" % door.name)
		assert_almost_eq(door.get_node("Panel").position.y, 0.0, 0.01, "%s slid all the way down" % door.name)
		assert_signal_emit_count(door, "moved", 1)
		assert_eq(door.collision_layer & Combat.WORLD_LAYER, Combat.WORLD_LAYER, "it blocks like a wall")


func test_a_shut_door_stops_hopmaru_foes_shuriken_and_the_hook() -> void:
	await _open()
	await _walk_in()
	await _wait_for_the_slide()
	var door_left_edge := door_left.global_position.x - SlidingDoor.WIDTH / 2.0
	var door_right_edge := door_left.global_position.x + SlidingDoor.WIDTH / 2.0
	# Hopmaru runs into the door behind him.
	Input.action_press(&"move_left")
	await wait_physics_frames(60)
	Input.action_release(&"move_left")
	assert_gt(level.player.global_position.x, door_right_edge + 15.0, "he stops at the shut door")
	# A guard shoved toward the door ahead stops at it (without it he would slide on to x 1840).
	guard_b.shove(1.0, 400.0)
	await wait_physics_frames(90)
	assert_lt(guard_b.global_position.x, door_right.global_position.x - SlidingDoor.WIDTH / 2.0,
		"the guard stops at the shut door")
	# A shuriken thrown at the door behind him stops at it (its range would carry it on to x 284).
	level.player.respawn_at(Vector2(560, ON_FLOOR_Y))
	await wait_physics_frames(5)
	assert_lt(level.player.facing(), 0.0, "he faces the door behind him")
	await _tap(&"throw")
	var stars := get_tree().get_nodes_in_group("shurikens")
	assert_eq(stars.size(), 1, "he threw one")
	var star: Node2D = stars[0]
	var furthest := star.global_position.x
	for i in 60:
		if not is_instance_valid(star):
			break
		furthest = minf(furthest, star.global_position.x)
		await wait_physics_frames(1)
	assert_false(is_instance_valid(star), "the shuriken broke on the door")
	assert_gt(furthest, door_left_edge - 12.0, "it never got past the door")
	# A foe beyond the door behind him is out of the Hook's sight, though well within its reach.
	var samurai: Enemy = SamuraiScene.instantiate()
	var tuning: EnemyTuning = samurai.tuning.duplicate()
	tuning.patrol_distance = 0.0
	samurai.tuning = tuning
	samurai.position = Vector2(330, ON_FLOOR_Y)
	level.add_child(samurai)
	await wait_physics_frames(2)
	level.player.learn_skill(&"hook")
	await _tap(&"hook")
	await wait_seconds(level.player.tuning.hook_catch_window + 0.05)
	assert_false(level.player.is_hook_pulling(), "the shut door blocks the Hook")
	# Once the pack is beaten and the door is up, the same Hook shot catches him.
	_beat(guard_a)
	_beat(guard_b)
	await _wait_for_the_slide()
	await _tap(&"hook")
	assert_true(level.player.is_hook_pulling(), "with the door open, the Hook catches the foe")


func test_beating_the_pack_opens_both_doors() -> void:
	await _open()
	await _walk_in()
	await _wait_for_the_slide()
	watch_signals(door_left)
	_beat(guard_a)
	await wait_physics_frames(2)
	assert_eq(room.rules().state, RoomRules.State.SHUT, "one guard still stands")
	_beat(guard_b)
	await wait_physics_frames(2)
	assert_eq(room.rules().state, RoomRules.State.CLEARED)
	assert_false(door_left.is_shut())
	assert_false(door_right.is_shut())
	await _wait_for_the_slide()
	assert_false(_blocks(door_left))
	assert_false(_blocks(door_right))
	assert_almost_eq(door_left.get_node("Panel").position.y, -door_left.height, 0.01, "it slid back up into the rock")
	assert_signal_emit_count(door_left, "moved", 1)
	assert_eq(room.no_safe_ground(), [], "a cleared room is safe ground again")


func test_a_fall_in_a_shut_room_comes_back_outside_and_the_exit_stays_shut() -> void:
	await _open()
	await _walk_in()
	Input.action_press(&"move_right")
	var fell := await _until_a_fall()
	Input.action_release(&"move_right")
	assert_true(fell, "he walked into the room's pit")
	await wait_physics_frames(3)
	assert_eq(level.player.health.hp, level.player.health.max_hp - 1)
	assert_lt(level.player.global_position.x, SPAN.position.x, "he comes back outside the room")
	assert_lt(level.player.global_position.x, door_left.global_position.x + SlidingDoor.WIDTH / 2.0,
		"on the entry door's side")
	assert_almost_eq(level.player.global_position.y, ON_FLOOR_Y, 2.0, "on the floor")
	assert_eq(room.rules().state, RoomRules.State.REOPENED)
	assert_false(door_left.is_shut(), "the entry door opens")
	assert_false(_blocks(door_left), "he is never pushed by the door he comes back beside")
	assert_true(door_right.is_shut(), "the exit door stays shut")
	assert_true(_blocks(door_right))
	for guard: PrisonGuard in [guard_a, guard_b]:
		assert_true(is_instance_valid(guard) and guard.is_inside_tree(), "%s still stands" % guard.name)
		assert_eq(guard.health.hp, guard.health.max_hp, "%s is as he was" % guard.name)
	# Walking back in shuts the way he came again.
	var shut := await _walk_right_until(func() -> bool: return room.rules().state == RoomRules.State.SHUT)
	assert_true(shut, "walking back in shuts the room again")
	assert_true(door_left.is_shut())


func test_a_foe_freed_or_fallen_counts_as_beaten() -> void:
	await _open()
	await _walk_in()
	guard_a.queue_free()
	await wait_physics_frames(2)
	assert_eq(room.rules().state, RoomRules.State.SHUT, "the other guard still stands")
	_beat(guard_b)
	await wait_physics_frames(2)
	assert_eq(room.rules().state, RoomRules.State.CLEARED, "a guard gone from the level counts as beaten")
	assert_false(door_left.is_shut())
	assert_false(door_right.is_shut())


func test_a_foe_added_later_must_be_beaten_too() -> void:
	await _open()
	var extra: PrisonGuard = guard_a.duplicate()
	extra.position = Vector2(1500, ON_FLOOR_Y)
	level.add_child(extra)
	room.add_foe(extra)
	await _walk_in()
	_beat(guard_a)
	_beat(guard_b)
	await wait_physics_frames(2)
	assert_eq(room.rules().state, RoomRules.State.SHUT, "the added guard still stands")
	_beat(extra)
	await wait_physics_frames(2)
	assert_eq(room.rules().state, RoomRules.State.CLEARED)


func test_kasumi_never_trips_a_room() -> void:
	Progress.mark_cleared(Kasumi.FREED_BY)
	await _open()
	var kasumi := level.kasumi()
	assert_not_null(kasumi, "she came along")
	if kasumi == null:
		return
	# She stands well inside the room, ahead of him: nothing shuts.
	kasumi.wait_at(Vector2(700, ON_FLOOR_Y))
	await wait_physics_frames(10)
	assert_eq(room.rules().state, RoomRules.State.WAITING, "she never trips the room")
	assert_false(door_left.is_shut())
	assert_false(door_right.is_shut())
	assert_eq(room.no_safe_ground(), [SPAN])
	# She follows him in again; the door that shuts behind him never stops her.
	kasumi.resume()
	await _walk_in()
	Input.action_press(&"move_right")
	await wait_physics_frames(30)
	Input.action_release(&"move_right")
	await wait_seconds(1.0)
	assert_gt(kasumi.global_position.x, door_left.global_position.x + SlidingDoor.WIDTH / 2.0,
		"she retraced his path past the shut door")
	assert_true(door_left.is_shut())
	assert_eq(room.rules().state, RoomRules.State.SHUT, "she is never a foe that could clear it")
	_beat(guard_a)
	_beat(guard_b)
	await wait_physics_frames(2)
	assert_eq(room.rules().state, RoomRules.State.CLEARED, "the pack alone is the room's foes")


func test_safe_ground_is_never_recorded_inside_a_shut_room() -> void:
	await _open()
	await _walk_in()
	await _walk_right_until(func() -> bool: return level.player.global_position.x > 650.0)
	await wait_physics_frames(30)
	assert_true(SPAN.has_point(level.player.global_position), "he stood still inside the room")
	await _drop_into_the_pit_below()
	assert_lt(level.player.global_position.x, SPAN.position.x, "he comes back outside the room")
	# Once cleared, the room is safe ground like any other.
	_beat(guard_a)
	_beat(guard_b)
	await wait_physics_frames(2)
	level.player.respawn_at(Vector2(700, ON_FLOOR_Y))
	# Safe ground is never recorded while he is invulnerable, as he is for a while after the fall.
	for i in MAX_FRAMES:
		if not level.player.health.is_invulnerable():
			break
		await wait_physics_frames(1)
	assert_false(level.player.health.is_invulnerable())
	await wait_physics_frames(10)
	await _drop_into_the_pit_below()
	assert_almost_eq(level.player.global_position.x, 700.0, 2.0, "a cleared room's floor is safe ground")
