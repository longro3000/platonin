# ABOUTME: Integration tests for Kasumi with the real player scene and real input: she retraces Hopmaru's path half a
# ABOUTME: second late, draws behind him, nothing touches or hooks her, and a pit respawn blinks her back to him.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const KasumiScene := preload("res://scenes/kasumi.tscn")
const BACKDROPS := [
	"res://scenes/backdrop.tscn",
	"res://scenes/bamboo_backdrop.tscn",
	"res://scenes/temple_backdrop.tscn",
	"res://scenes/prison_backdrop.tscn",
]
const FLOOR_Y := 600.0
const STAND_Y := FLOOR_Y - 16.0
const ACTIONS := ["move_left", "move_right", "move_up", "move_down", "jump", "dash", "hook", "slash"]
## Physics ticks in her half-second delay at the 60 ticks a second the tests run at.
const DELAY_FRAMES := 30

var player: Player
var kasumi: Kasumi


func before_each() -> void:
	var ground: Platform = PlatformScene.instantiate()
	ground.size = Vector2(6000, 40)
	ground.position = Vector2(0, FLOOR_Y + 20.0)
	add_child_autofree(ground)
	player = PlayerScene.instantiate()
	player.position = Vector2(0, STAND_Y)
	add_child_autofree(player)
	kasumi = KasumiScene.instantiate()
	add_child_autofree(kasumi)
	await wait_physics_frames(4)


func after_each() -> void:
	for action in ACTIONS:
		Input.action_release(action)
	for group in ["damage_numbers", "hit_sparks", "dash_shadows"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()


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


func _sprite() -> AnimatedSprite2D:
	return kasumi.get_node("Sprite")


func _puff() -> AnimatedSprite2D:
	return kasumi.get_node("Puff")


func test_she_has_every_pose_and_her_puff() -> void:
	var frames := _sprite().sprite_frames
	var counts := {&"idle": 2, &"run": 4, &"jump": 1, &"fall": 1, &"wall_slide": 1, &"dash": 2, &"caged": 2}
	for pose in counts:
		assert_true(frames.has_animation(pose), "%s has frames" % pose)
		if frames.has_animation(pose):
			assert_eq(frames.get_frame_count(pose), counts[pose], "%s frame count" % pose)
	assert_eq(_puff().sprite_frames.get_frame_count(&"puff"), 4)
	var frame_size := frames.get_frame_texture(&"idle", 0).get_size() * _sprite().scale
	assert_eq(frame_size, Vector2(32, 32), "the same cube size as Hopmaru")


func test_follow_starts_her_following_just_behind_him_in_a_puff() -> void:
	assert_false(kasumi.is_following())
	kasumi.follow(player)
	assert_true(kasumi.is_following())
	assert_true(_puff().visible, "she appears in a smoke puff")
	assert_true(_puff().is_playing())
	await wait_physics_frames(1)
	assert_almost_eq(kasumi.global_position, player.global_position - Vector2(20, 0), Vector2(0.5, 0.5))


func test_caged_pose_sits_her_in_the_cage_and_stops_her_following() -> void:
	kasumi.follow(player)
	kasumi.caged_pose()
	assert_false(kasumi.is_following())
	assert_eq(_sprite().animation, &"caged")
	var at := kasumi.global_position
	_send(&"move_right", true)
	await wait_physics_frames(40)
	assert_eq(kasumi.global_position, at, "a caged Kasumi stays put")
	assert_eq(_sprite().animation, &"caged")


func test_follows_the_player_through_a_jump() -> void:
	kasumi.follow(player)
	# Keyed by physics tick, so the comparison holds however many ticks one awaited frame spans.
	var his := {}
	var hers := {}
	var her_poses: Array[StringName] = []
	_send(&"move_right", true)
	for i in 40:
		await wait_physics_frames(1)
		his[Engine.get_physics_frames()] = player.global_position
	_send(&"jump", true)
	for i in 80:
		await wait_physics_frames(1)
		var tick := Engine.get_physics_frames()
		his[tick] = player.global_position
		hers[tick] = kasumi.global_position
		her_poses.append(_sprite().animation)
	var lowest_y := STAND_Y
	for tick in his:
		lowest_y = minf(lowest_y, (his[tick] as Vector2).y)
	assert_lt(lowest_y, STAND_Y - 60.0, "he really jumped")
	var compared := 0
	for tick in hers:
		if his.has(tick - DELAY_FRAMES):
			assert_almost_eq(hers[tick] as Vector2, his[tick - DELAY_FRAMES] as Vector2, Vector2(0.5, 0.5),
				"his spot half a second ago (tick %d)" % tick)
			compared += 1
	assert_gt(compared, 60, "most of the jump was compared")
	assert_has(her_poses, &"jump", "she plays his jump pose too")
	assert_false(_sprite().flip_h, "she faces his way")


func test_she_never_collides_and_nothing_hits_her() -> void:
	kasumi.global_position = Vector2(400, STAND_Y - 150.0)
	var root: Node = kasumi
	assert_false(root is CollisionObject2D, "she is no body or area herself")
	assert_eq(kasumi.find_children("*", "CollisionObject2D", true, false).size(), 0, "no bodies or areas")
	assert_false(kasumi.is_in_group("enemies"))
	for node in kasumi.find_children("*", "", true, false):
		assert_false(node.is_in_group("enemies"), "%s is no foe" % node.name)
	var hazard := Hazard.new()
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(48, 48)
	shape.shape = box
	hazard.add_child(shape)
	hazard.global_position = Vector2(300, STAND_Y - 150.0)
	add_child_autofree(hazard)
	await wait_physics_frames(1)
	hazard.collision_mask = 0xFFFFFFFF
	for i in 20:
		hazard.global_position.x += 10.0
		await wait_physics_frames(1)
		assert_eq(hazard.get_overlapping_areas().size(), 0, "no area of hers (frame %d)" % i)
		assert_eq(hazard.get_overlapping_bodies().size(), 0, "no body of hers (frame %d)" % i)


func test_the_hook_never_picks_her() -> void:
	player.learn_skill(&"hook")
	kasumi.global_position = player.global_position + Vector2(100, 0)
	watch_signals(player)
	await _tap(&"hook")
	await wait_physics_frames(5)
	assert_signal_not_emitted(player, "hooked")
	assert_false(player.is_hook_pulling())
	assert_false(player.is_swinging())


func test_she_draws_behind_hopmaru() -> void:
	assert_lt(kasumi.z_index, player.z_index)


func test_she_draws_in_front_of_every_backdrop() -> void:
	for path in BACKDROPS:
		var backdrop: Node2D = (load(path) as PackedScene).instantiate()
		assert_lt(backdrop.z_index, kasumi.z_index, "%s stays behind her" % path)
		backdrop.free()


func test_she_updates_after_he_moves_each_frame() -> void:
	assert_gt(kasumi.process_physics_priority, player.process_physics_priority)


func test_a_pit_respawn_blinks_her() -> void:
	kasumi.follow(player)
	_send(&"move_right", true)
	await wait_physics_frames(40)
	_send(&"move_right", false)
	await wait_physics_frames(2)
	watch_signals(kasumi)
	var spot := Vector2(-800, STAND_Y)
	player.fall_into_pit(spot)
	await wait_physics_frames(1)
	assert_signal_emitted(kasumi, "blinked")
	assert_true(_puff().visible, "she blinks back in a puff")
	assert_almost_eq(kasumi.global_position, spot - Vector2(20, 0), Vector2(0.5, 0.5), "just behind him")
	await wait_physics_frames(40)
	assert_almost_eq(kasumi.global_position, player.global_position - Vector2(20, 0), Vector2(0.5, 0.5),
		"she never walks the old path back")


func test_motion_pose_is_his_movement_without_attacks() -> void:
	assert_eq(player.motion_pose(), &"idle")
	await _tap(&"slash")
	await wait_physics_frames(1)
	assert_eq((player.get_node("Sprite") as AnimatedSprite2D).animation, &"slash", "his own sprite slashes")
	assert_eq(player.motion_pose(), &"idle", "his motion pose stays idle")
	_send(&"jump", true)
	await wait_physics_frames(3)
	assert_eq(player.motion_pose(), &"jump")


func test_wait_at_stands_her_idle_at_the_spot_while_he_walks_on() -> void:
	kasumi.follow(player)
	await wait_physics_frames(2)
	var spot := Vector2(-200, STAND_Y)
	kasumi.wait_at(spot)
	assert_true(kasumi.is_waiting())
	assert_false(kasumi.is_following(), "a waiting Kasumi follows no one")
	_send(&"move_right", true)
	await wait_physics_frames(40)
	assert_eq(kasumi.global_position, spot, "she stays at the spot")
	assert_eq(_sprite().animation, &"idle")
	assert_false(_sprite().flip_h, "she faces the way he went")


func test_resume_follows_him_again_from_just_behind_him_in_a_puff() -> void:
	kasumi.follow(player)
	await wait_physics_frames(2)
	kasumi.wait_at(Vector2(-200, STAND_Y))
	_send(&"move_right", true)
	await wait_physics_frames(40)
	_send(&"move_right", false)
	await wait_physics_frames(20)
	_puff().hide()
	kasumi.resume()
	assert_false(kasumi.is_waiting())
	assert_true(kasumi.is_following(), "she follows the same Hopmaru again")
	assert_true(_puff().visible, "she blinks to him in a puff")
	await wait_physics_frames(1)
	assert_almost_eq(kasumi.global_position, player.global_position - Vector2(20, 0), Vector2(0.5, 0.5),
		"just behind him")
