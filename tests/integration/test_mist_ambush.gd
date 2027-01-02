# ABOUTME: Integration tests for the mist swirl and foes hiding in the mist: on the mist maze a hidden samurai can't be hit
# ABOUTME: or hooked and a swirl always plays at his spot before he steps out; on the mist room maze he keeps his room shut.
extends GutTest

const MistMazeScene := preload("res://tests/fixtures/mist_maze.tscn")
const MistRoomMazeScene := preload("res://tests/fixtures/mist_room_maze.tscn")
const MistSwirlScene := preload("res://scenes/mist_swirl.tscn")
const ACTIONS := ["move_left", "move_right", "move_up", "move_down", "jump", "dash", "slash", "throw", "hook"]
## Physics frames to wait at most for something to happen, so a stuck ambush fails the test instead of hanging it.
const MAX_FRAMES := 240
## Where Hopmaru stands to strike from afar (shuriken, Hook) and from beside the foe (katana), left of it.
const FAR_OFF := Vector2(-150, 0)
const BESIDE := Vector2(-40, 0)
## Where Hopmaru stands to wake the foe: inside its wake reach, past his own clear circle, so the foe stands in the mist.
const WAKING := Vector2(-200, 0)

var level: Level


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


func _open(scene: PackedScene) -> void:
	level = scene.instantiate()
	add_child(level)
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


## Puts Hopmaru at offset from the foe, on its floor, and lets him settle.
func _stand_at(foe: Enemy, offset: Vector2) -> void:
	level.player.global_position = foe.global_position + offset
	level.player.velocity = Vector2.ZERO
	await wait_physics_frames(3)


## Waits until check() holds (at most MAX_FRAMES); returns whether it did.
func _until(check: Callable) -> bool:
	for i in MAX_FRAMES:
		if check.call():
			return true
		await wait_physics_frames(1)
	return check.call()


## Every collision shape of the foe (its hurt area, its solid body, its attack hitbox) and whether it is off.
func _shapes_off(foe: Enemy) -> Array[bool]:
	var off: Array[bool] = []
	for shape: CollisionShape2D in foe.find_children("*", "CollisionShape2D", true, false):
		off.append(shape.disabled)
	return off


## The mist swirls standing in the level right now.
func _swirls() -> Array[MistSwirl]:
	var found: Array[MistSwirl] = []
	for child in level.get_children():
		if child is MistSwirl:
			found.append(child)
	return found


func _eyes_on(mist: Mist, foe: Enemy) -> bool:
	var shape_node := foe.get_node("CollisionShape2D") as CollisionShape2D
	var rect := shape_node.shape.get_rect()
	var body := Rect2(foe.global_position + shape_node.position + rect.position, rect.size)
	return mist.eyes().any(func(eye: Vector2) -> bool: return body.has_point(eye))


func _assert_hidden(foe: Enemy, why: String) -> void:
	assert_false(foe.is_visible_in_tree(), "%s: nothing of him shows" % why)
	assert_false(foe.can_process(), "%s: he does nothing" % why)
	assert_true(foe.is_inside_tree(), "%s: he stays in the level" % why)
	assert_false(_shapes_off(foe).has(false), "%s: his hurt area, body and hitbox are off" % why)


func test_a_swirl_plays_for_half_a_second_then_hides() -> void:
	var swirl: MistSwirl = MistSwirlScene.instantiate()
	add_child_autofree(swirl)
	assert_false(swirl.visible, "a swirl waits hidden until played")
	assert_almost_eq(swirl.duration(), AmbushRules.SWIRL_TIME, 0.001, "it lasts half a second")
	watch_signals(swirl)
	swirl.play()
	assert_true(swirl.visible, "played, it shows")
	await wait_seconds(AmbushRules.SWIRL_TIME / 2.0)
	assert_true(swirl.visible, "still playing a quarter second in")
	assert_signal_not_emitted(swirl, "finished")
	await wait_for_signal(swirl.finished, 2.0)
	assert_signal_emitted(swirl, "finished", "then it finishes")
	assert_false(swirl.visible, "and hides again")


func test_a_hidden_foe_cannot_be_hit_or_hooked() -> void:
	await _open(MistMazeScene)
	var ambush := level.get_node("Ambush1") as MistAmbush
	var foe := level.get_node("Samurai2") as Enemy
	var mist := level.get_node("Mist") as Mist
	var start := foe.global_position
	# Held still, the ambush never wakes, so the samurai stays hidden while Hopmaru strikes at him from close by.
	ambush.process_mode = Node.PROCESS_MODE_DISABLED
	level.player.learn_skill(&"hook")
	_assert_hidden(foe, "hidden")
	assert_false(_eyes_on(mist, foe), "and no eyes show in the mist where he hides")
	await _stand_at(foe, FAR_OFF)
	assert_gt(level.player.facing(), 0.0, "Hopmaru faces him")
	await _tap(&"hook")
	assert_false(level.player.is_hook_pulling(), "the Hook catches nothing")
	await _tap(&"throw")
	var star := get_tree().get_first_node_in_group("shurikens") as Node2D
	assert_not_null(star, "a shuriken flies at him")
	var flew_past := await _until(func() -> bool:
		return not is_instance_valid(star) or star.global_position.x > foe.global_position.x + 20.0)
	assert_true(flew_past and is_instance_valid(star), "and on through where he hides")
	await _stand_at(foe, BESIDE)
	await _tap(&"slash")
	await wait_physics_frames(10)
	assert_eq(foe.health.hp, foe.health.max_hp, "neither shuriken nor katana wounds him")
	assert_eq(foe.global_position, start, "nor does he fall or drift")
	_assert_hidden(foe, "still hidden")
	# Let go, the ambush wakes him; out, the same strikes land.
	ambush.process_mode = Node.PROCESS_MODE_INHERIT
	assert_true(await _until(func() -> bool: return foe.is_visible_in_tree()), "out of the mist he comes")
	await _tap(&"slash")
	await wait_physics_frames(3)
	assert_lt(foe.health.hp, foe.health.max_hp, "out, the katana wounds him")
	await _stand_at(foe, FAR_OFF)
	await _tap(&"hook")
	assert_true(level.player.is_hook_pulling(), "and the Hook catches him")


func test_the_swirl_always_plays_before_the_foe_appears() -> void:
	await _open(MistMazeScene)
	var ambush := level.get_node("Ambush1") as MistAmbush
	var foe := level.get_node("Samurai2") as Enemy
	var mist := level.get_node("Mist") as Mist
	# The physics tick each swirl came into the level on, and the tick the foe first showed on.
	var swirl_ticks: Array[int] = []
	var shown := {}
	level.child_entered_tree.connect(func(node: Node) -> void:
		if node is MistSwirl:
			swirl_ticks.append(Engine.get_physics_frames()))
	foe.visibility_changed.connect(func() -> void:
		if foe.visible and shown.is_empty():
			shown["tick"] = Engine.get_physics_frames())
	await _stand_at(foe, Vector2(-AmbushRules.WAKE_REACH - 100.0, 0))
	await wait_physics_frames(10)
	assert_eq(swirl_ticks, [] as Array[int], "past his wake reach no swirl plays")
	_assert_hidden(foe, "past his wake reach")
	await _stand_at(foe, WAKING)
	assert_eq(swirl_ticks.size(), 1, "within it a swirl plays")
	var swirl: MistSwirl = _swirls()[0]
	assert_true(swirl.is_visible_in_tree(), "the swirl shows")
	assert_almost_eq(swirl.global_position, foe.global_position, Vector2.ONE, "at the foe's spot")
	assert_gt(swirl.z_index, mist.z_index, "over the mist, so it is seen")
	assert_eq(ambush.rules().state, AmbushRules.State.SWIRLING)
	_assert_hidden(foe, "while it swirls")
	assert_true(await _until(func() -> bool: return foe.is_visible_in_tree()), "the foe steps out")
	assert_eq(swirl_ticks.size(), 1, "after the one swirl")
	var ticks := roundi(AmbushRules.SWIRL_TIME * Engine.physics_ticks_per_second)
	assert_gte(shown["tick"] - swirl_ticks[0], ticks, "once it has played half a second")
	assert_eq(ambush.rules().state, AmbushRules.State.OUT)
	assert_true(foe.can_process(), "out, he acts")
	assert_false(_shapes_off(foe).has(true), "and his hurt area, body and hitbox are on")
	await wait_process_frames(1)
	assert_true(_eyes_on(mist, foe), "still in the mist, he shows his eyes like any foe")
	assert_true(await _until(func() -> bool: return _swirls().is_empty()), "the swirl is gone once played")


func test_a_foe_in_a_room_keeps_the_room_shut_until_beaten_even_before_it_steps_out() -> void:
	await _open(MistRoomMazeScene)
	var room := level.get_node("Room1") as LockedRoom
	var ambush := level.get_node("Ambush1") as MistAmbush
	var foe := level.get_node("Samurai1") as Enemy
	var doors: Array[SlidingDoor] = [level.get_node("Door1"), level.get_node("Door2")]
	Input.action_press(&"move_right")
	var shut := await _until(func() -> bool: return room.rules().state == RoomRules.State.SHUT)
	Input.action_release(&"move_right")
	assert_true(shut, "walking in shuts the room")
	assert_eq(ambush.rules().state, AmbushRules.State.HIDDEN, "while the samurai at its far end still hides")
	await wait_physics_frames(30)
	_assert_hidden(foe, "in the shut room")
	assert_eq(room.rules().state, RoomRules.State.SHUT, "a hidden foe keeps the room shut")
	for door in doors:
		assert_true(door.is_shut(), "%s stays shut" % door.name)
	await _stand_at(foe, WAKING)
	assert_true(await _until(func() -> bool: return foe.is_visible_in_tree()), "he steps out")
	assert_eq(room.rules().state, RoomRules.State.SHUT, "out, he keeps it shut too")
	foe.take_hit(foe.health.hp, 1.0)
	await wait_physics_frames(3)
	assert_eq(room.rules().state, RoomRules.State.CLEARED, "beaten, he clears the room")
	for door in doors:
		assert_false(door.is_shut(), "%s opens" % door.name)
