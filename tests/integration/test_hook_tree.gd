# ABOUTME: Integration tests for the hook tree: a one-way canopy Hopmaru stands on and a branch point he swings from.
# ABOUTME: From the canopy the Hook skips the tree's own point and, aimed down, strikes a foe below.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const TreeScene := preload("res://scenes/hook_tree.tscn")
const SamuraiScene := preload("res://scenes/samurai.tscn")
const FLOOR_Y := 600.0
const STAND_Y := FLOOR_Y - 16.0
const ACTIONS := ["move_left", "move_right", "move_up", "move_down", "jump", "dash", "hook"]

var player: Player
var tree: HookTree


func before_each() -> void:
	var ground: Platform = PlatformScene.instantiate()
	ground.size = Vector2(3000, 40)
	ground.position = Vector2(0, FLOOR_Y + 20.0)
	add_child_autofree(ground)
	tree = TreeScene.instantiate()
	tree.trunk_height = 100.0
	tree.position = Vector2(0, FLOOR_Y)
	add_child_autofree(tree)
	player = PlayerScene.instantiate()
	player.position = Vector2(0, STAND_Y)
	add_child_autofree(player)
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


func _stand_on_canopy() -> void:
	player.position = Vector2(0, tree.canopy_top() - 20.0)
	player.velocity = Vector2.ZERO
	await wait_physics_frames(10)


func test_he_jumps_up_through_the_canopy_and_stands_on_it() -> void:
	_send(&"jump", true)
	var elapsed := 0.0
	while elapsed < 1.5 and player.standing_on() != tree.get_node("Canopy"):
		await wait_physics_frames(1)
		elapsed += get_physics_process_delta_time()
	_send(&"jump", false)
	assert_eq(player.standing_on(), tree.get_node("Canopy"))


func test_its_hook_point_is_a_ring_that_swings_him() -> void:
	tree.trunk_height = 190.0
	var point: HookRing = tree.get_node("HookPoint")
	assert_true(point.is_in_group(HookRing.GROUP))
	var expected := tree.global_position + Vector2(tree.branch_side * tree.branch_reach, -tree.trunk_height + tree.branch_drop)
	assert_eq(point.anchor(), expected)
	player.learn_skill(&"hook")
	await _tap(&"hook")
	await wait_physics_frames(1)
	assert_true(player.is_swinging())
	assert_eq(player.hooked_ring(), point)


func test_standing_on_its_canopy_the_hook_skips_its_own_point() -> void:
	player.learn_skill(&"hook")
	await _stand_on_canopy()
	assert_eq(player.standing_on(), tree.get_node("Canopy"))
	await _tap(&"hook")
	await wait_physics_frames(2)
	assert_false(player.is_swinging())


func test_jumping_off_its_canopy_toward_the_branch_the_hook_catches_it() -> void:
	tree.trunk_height = 200.0
	tree.branch_reach = 160.0
	player.learn_skill(&"hook")
	player.position = Vector2(40, tree.canopy_top() - 20.0)
	player.velocity = Vector2.ZERO
	await wait_physics_frames(10)
	assert_eq(player.standing_on(), tree.get_node("Canopy"))
	_send(&"move_right", true)
	_send(&"jump", true)
	await wait_physics_frames(6)
	_send(&"jump", false)
	var frames := 0
	while frames < 40 and not player.is_swinging():
		await _tap(&"hook")
		frames += 1
	assert_true(player.is_swinging(), "off the canopy, I catches the branch he jumped toward")
	assert_eq(player.hooked_ring(), tree.get_node("HookPoint"))


func test_from_its_canopy_down_and_hook_strikes_a_foe_below() -> void:
	var samurai: Enemy = SamuraiScene.instantiate()
	var tuning: EnemyTuning = samurai.tuning.duplicate()
	tuning.patrol_distance = 0.0
	samurai.tuning = tuning
	samurai.position = Vector2(40, STAND_Y)
	add_child_autofree(samurai)
	player.learn_skill(&"hook")
	await _stand_on_canopy()
	_send(&"move_down", true)
	await _tap(&"hook")
	await wait_seconds(0.6)
	_send(&"move_down", false)
	assert_true(samurai.health.is_dead(), "a sneak hit fells him")


func test_canopy_and_point_follow_the_exports() -> void:
	tree.canopy_width = 220.0
	var canopy: StaticBody2D = tree.get_node("Canopy")
	var shape: RectangleShape2D = canopy.get_node("CollisionShape2D").shape
	assert_eq(shape.size, Vector2(220.0, 16.0))
	assert_eq(tree.canopy_span(), Vector2(-110.0, 110.0))
	tree.trunk_height = 150.0
	assert_eq(tree.canopy_top(), FLOOR_Y - 150.0)
	tree.branch_side = -1
	var point: HookRing = tree.get_node("HookPoint")
	assert_eq(point.position, Vector2(-tree.branch_reach, -150.0 + tree.branch_drop))
