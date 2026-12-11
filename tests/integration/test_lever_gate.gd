# ABOUTME: Integration tests for levers and iron gates on the lever course: blades pull a lever and its gate rises; a
# ABOUTME: gate out of view holds the level still while the camera pans to it and back, then play resumes as it was.
extends GutTest

const CourseScene := preload("res://tests/e2e/fixtures/lever_course.tscn")
const SamuraiScene := preload("res://scenes/samurai.tscn")
const MonkScene := preload("res://scenes/temple_monk.tscn")
const ArrowScene := preload("res://scenes/arrow.tscn")
const LeverScene := preload("res://scenes/lever.tscn")
const GateScene := preload("res://scenes/iron_gate.tscn")
const FLOOR_TOP := 700.0
const ON_FLOOR_Y := FLOOR_TOP - 16.0
## The whole hold: the pan to the gate, the hold there, and the pan back.
const HOLD_TIME := 2.0 * Level.PAN_TIME + Level.PAN_HOLD
## Physics frames to wait at most for a hold to end, so a stuck hold fails the test instead of hanging it.
const MAX_HOLD_FRAMES := 240

var level: Level
var near_lever: Lever
var near_gate: IronGate
var far_lever: Lever
var far_gate: IronGate


func before_each() -> void:
	level = CourseScene.instantiate()
	add_child_autofree(level)
	near_lever = level.get_node("LeverNear")
	near_gate = level.get_node("GateNear")
	far_lever = level.get_node("LeverFar")
	far_gate = level.get_node("GateFar")
	watch_signals(near_lever)
	watch_signals(near_gate)
	watch_signals(far_lever)
	watch_signals(far_gate)
	await wait_physics_frames(5)


func after_each() -> void:
	Input.action_release(&"slash")
	for group in ["damage_numbers", "hit_sparks"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()


func _camera() -> ShakeCamera:
	return level.player.get_node("Camera2D")


## What the camera shows right now, in world coordinates.
func _view(camera: ShakeCamera) -> Rect2:
	var size := camera.get_viewport_rect().size / camera.zoom
	return Rect2(camera.get_screen_center_position() - size / 2.0, size)


func _tap(action: StringName) -> void:
	var down := InputEventAction.new()
	down.action = action
	down.pressed = true
	Input.parse_input_event(down)
	Input.flush_buffered_events()
	await wait_physics_frames(2)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()


## A lever and its gate standing on their own, outside any level.
func _lever_with_gate() -> Lever:
	var pair := Node2D.new()
	add_child_autofree(pair)
	var gate: IronGate = GateScene.instantiate()
	gate.name = "Gate"
	pair.add_child(gate)
	var lever: Lever = LeverScene.instantiate()
	lever.gate = NodePath("../Gate")
	pair.add_child(lever)
	return lever


## Waits, a physics frame at a time, until the level holds still (from the end of the frame a lever is pulled in). It
## returns on the first physics frame after, before anything could move.
func _until_frozen() -> void:
	for i in 3:
		if level.process_mode == Node.PROCESS_MODE_DISABLED:
			return
		await get_tree().physics_frame
	fail_test("the level never held still")


## Waits, a physics frame at a time, until the level's hold ends. It returns on the first physics frame after, before
## anything in the level has moved again.
func _until_the_hold_ends() -> void:
	for i in MAX_HOLD_FRAMES:
		if not level.is_holding():
			return
		await get_tree().physics_frame
	fail_test("the hold never ended")


func test_a_slash_pulls_the_lever_and_its_gate_rises() -> void:
	near_lever.take_strike(1, 1.0, &"slash")
	assert_true(near_lever.is_pulled())
	assert_signal_emit_count(near_lever, "pulled", 1)
	assert_false(near_gate.is_open(), "it takes the gate RISE_TIME to rise")
	await wait_seconds(IronGate.RISE_TIME + 0.1)
	assert_true(near_gate.is_open())
	assert_true(near_gate.get_node("CollisionShape2D").disabled, "a risen gate lets Hopmaru through")
	assert_almost_eq(near_gate.get_node("Bars").position.y, -near_gate.height, 0.01, "its bars rose their full height")
	assert_signal_emit_count(near_gate, "opened", 1)


func test_a_gate_knows_the_space_it_fills() -> void:
	assert_eq(near_gate.world_rect(), Rect2(Vector2(404, 572), Vector2(IronGate.WIDTH, 128)))


func test_a_closed_gate_is_solid() -> void:
	assert_false(near_gate.is_open())
	assert_false(near_gate.get_node("CollisionShape2D").disabled)
	assert_eq(near_gate.collision_layer & Combat.WORLD_LAYER, Combat.WORLD_LAYER, "it blocks like a wall")
	var shape: RectangleShape2D = near_gate.get_node("CollisionShape2D").shape
	assert_eq(shape.size, Vector2(IronGate.WIDTH, near_gate.height))


func test_shuriken_never_pull_it() -> void:
	for i in 3:
		near_lever.take_hit(1, 1.0)
	assert_false(near_lever.is_pulled())
	assert_signal_not_emitted(near_lever, "pulled")
	assert_gt(get_tree().get_nodes_in_group("hit_sparks").size(), 0, "a shuriken clinks off it")
	await wait_seconds(IronGate.RISE_TIME + 0.1)
	assert_false(near_gate.is_open())


func test_a_dive_strike_pulls_it() -> void:
	near_lever.take_strike(2, 0.0, &"dive_strike")
	assert_true(near_lever.is_pulled())


func test_a_real_dive_strike_landing_beside_a_wall_lever_pulls_it() -> void:
	# Hopmaru in the air 40px short of the near lever, which hangs on the wall 32px over the floor: Down + J plunges him.
	var player := level.player
	player.learn_skill(&"dive_strike")
	watch_signals(player)
	player.global_position = Vector2(near_lever.global_position.x - 40.0, FLOOR_TOP - 140.0)
	player.velocity = Vector2.ZERO
	await wait_physics_frames(2)
	var down := InputEventAction.new()
	down.action = &"move_down"
	down.pressed = true
	Input.parse_input_event(down)
	Input.flush_buffered_events()
	await _tap(&"slash")
	for frame in 60:
		if player.is_on_floor():
			break
		await wait_physics_frames(1)
	Input.action_release(&"move_down")
	assert_signal_emitted(player, "dive_struck", "Down + J in the air is a Dive Strike")
	assert_signal_emitted(player, "dive_landed", "it lands")
	assert_true(near_lever.is_pulled(), "the Dive Strike pulls the lever beside where it lands")
	await wait_seconds(IronGate.RISE_TIME + 0.1)
	assert_true(near_gate.is_open(), "and its gate rises")


func test_every_blade_pulls_it_but_the_hook_does_not() -> void:
	for kind in [&"slash", &"spin", &"dash_slash", &"spear_charge"]:
		var lever := _lever_with_gate()
		lever.take_strike(1, 1.0, kind)
		assert_true(lever.is_pulled(), kind)
	near_lever.take_strike(1, 1.0, &"hook")
	assert_false(near_lever.is_pulled(), "the Hook is no blade")


func test_melee_hits_reach_it() -> void:
	assert_eq(near_lever.collision_layer, Combat.HITTABLE_LAYER, "on the layer Hopmaru's katana and shuriken hit")
	Combat.melee_hit(near_lever, 1, 1.0, &"slash")
	assert_true(near_lever.is_pulled())


func test_a_pulled_lever_shows_it() -> void:
	var sprite: Sprite2D = near_lever.get_node("Sprite")
	assert_eq(sprite.frame, 0, "up")
	near_lever.take_strike(1, 1.0, &"slash")
	assert_eq(sprite.frame, 1, "pulled")


func test_a_gate_on_screen_opens_without_a_hold() -> void:
	assert_true(_view(_camera()).encloses(near_gate.world_rect()), "the near gate starts in view")
	near_lever.take_strike(1, 1.0, &"slash")
	assert_false(level.is_holding())
	for i in 4:
		await wait_seconds(0.2)
		assert_false(level.is_holding())
	assert_eq(level.process_mode, Node.PROCESS_MODE_INHERIT)
	assert_true(near_gate.is_open())


func test_an_off_screen_gate_holds_the_level_while_the_camera_pans() -> void:
	var samurai: Enemy = SamuraiScene.instantiate()
	samurai.position = Vector2(700, ON_FLOOR_Y)
	level.add_child(samurai)
	var player := level.player
	await wait_seconds(0.3)
	assert_false(_view(_camera()).intersects(far_gate.world_rect()), "the far gate starts out of view")
	player.global_position = Vector2(200, ON_FLOOR_Y - 60.0)
	player.velocity = Vector2(140, -260)
	far_lever.take_strike(1, 1.0, &"slash")
	assert_true(level.is_holding())
	await _until_frozen()
	var samurai_at := samurai.global_position
	var velocity := player.velocity
	var player_at := player.global_position
	await wait_seconds(0.5)
	assert_true(level.is_holding())
	assert_eq(samurai.global_position, samurai_at, "foes hold still")
	assert_eq(player.velocity, velocity, "Hopmaru holds still")
	assert_eq(player.global_position, player_at)
	await wait_seconds(HOLD_TIME - 0.5 + 0.2)
	assert_false(level.is_holding())
	assert_true(far_gate.is_open())
	assert_eq(level.process_mode, Node.PROCESS_MODE_INHERIT)
	assert_eq(_camera().process_mode, Node.PROCESS_MODE_INHERIT)
	assert_eq(far_gate.process_mode, Node.PROCESS_MODE_INHERIT)
	await wait_physics_frames(5)
	assert_ne(player.global_position, player_at, "play goes on after the hold")


func test_hopmaru_slashes_the_far_lever_and_the_level_holds() -> void:
	var player := level.player
	player.global_position = Vector2(far_lever.global_position.x - 30.0, ON_FLOOR_Y)
	await wait_physics_frames(10)
	await _tap(&"slash")
	assert_true(far_lever.is_pulled(), "his katana pulls it")
	assert_true(level.is_holding())
	await _until_frozen()
	await _until_the_hold_ends()
	assert_true(far_gate.is_open())


func test_the_camera_shows_the_gate_rising_and_comes_back() -> void:
	var camera := _camera()
	var home := camera.get_screen_center_position()
	far_lever.take_strike(1, 1.0, &"slash")
	await wait_seconds(Level.PAN_TIME / 2.0)
	assert_false(far_gate.is_open(), "the gate waits for the camera")
	assert_almost_eq(far_gate.get_node("Bars").position.y, 0.0, 0.01, "still shut while the camera is on its way")
	await wait_seconds(Level.PAN_TIME / 2.0 + 0.1)
	assert_true(_view(camera).encloses(far_gate.world_rect()), "the camera holds on the gate")
	assert_true(camera.is_panning())
	assert_false(far_gate.is_open(), "it rises while the camera holds there")
	await wait_seconds(IronGate.RISE_TIME)
	assert_true(far_gate.is_open(), "it is fully up before the camera leaves")
	assert_true(_view(camera).encloses(far_gate.world_rect()))
	await _until_the_hold_ends()
	assert_false(camera.is_panning())
	assert_almost_eq(camera.get_screen_center_position().x, home.x, 2.0, "the camera is back on Hopmaru")


func test_the_pan_stays_inside_the_camera_limits() -> void:
	var camera := _camera()
	var limits := Rect2(camera.limit_left, camera.limit_top, camera.limit_right - camera.limit_left,
		camera.limit_bottom - camera.limit_top)
	far_lever.take_strike(1, 1.0, &"slash")
	await wait_seconds(Level.PAN_TIME + 0.1)
	var view := _view(camera)
	assert_true(limits.grow(1.0).encloses(view), "the view %s stays inside the level's limits %s" % [view, limits])
	assert_true(view.encloses(far_gate.world_rect()), "and still shows the whole gate")
	await _until_the_hold_ends()


func test_pan_to_eases_there_holds_and_comes_back() -> void:
	var camera := _camera()
	var home := camera.get_screen_center_position()
	var target := home + Vector2(300, 0)
	var done := [false]
	camera.pan_to(target, 0.3).connect(func() -> void: done[0] = true)
	await wait_seconds(ShakeCamera.PAN_TIME + 0.15)
	assert_almost_eq(camera.get_screen_center_position(), target, Vector2(2, 2), "there, and holding")
	await wait_seconds(ShakeCamera.PAN_TIME + 0.15 - 0.1)
	assert_false(done[0], "still on the way back")
	await wait_seconds(0.2)
	assert_true(done[0], "back after the pan there, the hold and the pan back")
	assert_almost_eq(camera.get_screen_center_position(), home, Vector2(2, 2))


func test_nothing_hurts_hopmaru_during_the_hold() -> void:
	var player := level.player
	var hp := player.health.hp
	far_lever.take_strike(1, 1.0, &"slash")
	var arrow: Projectile = ArrowScene.instantiate()
	arrow.launch(-1.0, 60.0, 40.0, 1)
	add_child_autofree(arrow)
	arrow.global_position = player.global_position
	await wait_physics_frames(10)
	# What an arrow overlapping him does: it hits his hurtbox.
	player.get_node("Hurtbox").take_hit(1, -1.0)
	assert_eq(player.health.hp, hp)
	await _until_the_hold_ends()
	player.get_node("Hurtbox").take_hit(1, -1.0)
	assert_eq(player.health.hp, hp - 1, "after the hold he can be hurt again")


func test_pulling_a_pulled_lever_again_does_nothing() -> void:
	far_lever.take_strike(1, 1.0, &"slash")
	await wait_seconds(0.5)
	far_lever.take_strike(1, 1.0, &"slash")
	level.hold_for_gate(far_gate)
	assert_false(_view(_camera()).intersects(near_gate.world_rect()), "the near gate is out of view mid-pan")
	level.hold_for_gate(near_gate)
	await wait_seconds(HOLD_TIME - 0.5 + 0.2)
	assert_false(level.is_holding(), "the hold ended on time: nothing doubled it up")
	assert_eq(level.process_mode, Node.PROCESS_MODE_INHERIT)
	far_lever.take_strike(1, 1.0, &"slash")
	far_lever.take_strike(2, 0.0, &"dive_strike")
	assert_false(level.is_holding(), "a pulled lever starts no second hold")
	assert_false(_camera().is_panning())
	assert_signal_emit_count(far_lever, "pulled", 1)
	await wait_seconds(0.2)
	assert_signal_emit_count(far_gate, "opened", 1)


func test_play_resumes_exactly_where_it_stopped() -> void:
	var player := level.player
	player.global_position = Vector2(600, ON_FLOOR_Y)
	var monk: TempleMonk = MonkScene.instantiate()
	monk.tuning = monk.tuning.duplicate()
	monk.tuning.patrol_distance = 0.0
	monk.position = Vector2(660, ON_FLOOR_Y)
	level.add_child(monk)
	await wait_until(func() -> bool: return monk.brain.state == EnemyBrain.State.WINDUP, 3.0)
	assert_eq(monk.brain.state, EnemyBrain.State.WINDUP, "the monk winds up at Hopmaru")
	player.global_position.y -= 40.0
	player.velocity = Vector2(-90, -320)
	far_lever.take_strike(2, 0.0, &"dive_strike")
	assert_true(level.is_holding())
	await _until_frozen()
	var velocity := player.velocity
	assert_lt(velocity.y, 0.0, "he is still rising when the level holds")
	var windup_left := monk.brain.time_left()
	assert_gt(windup_left, 0.0)
	await _until_the_hold_ends()
	assert_almost_eq(player.velocity, velocity, Vector2(1, 1), "Hopmaru flies on as he was")
	assert_eq(monk.brain.state, EnemyBrain.State.WINDUP, "the monk is still winding up")
	assert_almost_eq(monk.brain.time_left(), windup_left, 0.02, "with the same time left")


func test_a_lever_and_its_gate_share_a_mark_colour() -> void:
	assert_eq(near_lever.mark, near_gate.mark)
	assert_eq(far_lever.mark, far_gate.mark)
	var near_colour: Color = near_lever.get_node("Mark").color
	assert_eq(near_colour, IronGate.MARK_COLORS[near_lever.mark])
	assert_eq(near_gate.get_node("Bars/Mark").color, near_colour)
	var far_colour: Color = far_lever.get_node("Mark").color
	assert_eq(far_gate.get_node("Bars/Mark").color, far_colour)
	assert_ne(near_colour, far_colour, "different pairs carry different marks")


func test_every_mark_colour_is_its_own() -> void:
	assert_eq(IronGate.MARK_COLORS.size(), 4, "marks 0..3")
	for i in IronGate.MARK_COLORS.size():
		for j in range(i + 1, IronGate.MARK_COLORS.size()):
			assert_ne(IronGate.MARK_COLORS[i], IronGate.MARK_COLORS[j])
	assert_eq(Lever.MARK_COLORS, IronGate.MARK_COLORS, "shared with the lever")
