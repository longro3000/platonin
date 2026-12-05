# ABOUTME: Integration tests for cover props (crate, barrel): solid to walk into, stand-on-able, stop arrows,
# ABOUTME: turn patrolling enemies around, and hide the player from enemies when standing between them.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const SamuraiScene := preload("res://scenes/samurai.tscn")
const ArcherScene := preload("res://scenes/archer.tscn")
const PROPS := {
	"crate": preload("res://scenes/crate.tscn"),
	"barrel": preload("res://scenes/barrel.tscn"),
}
## Floor top is at y=180; the player and enemies stand at this height.
const STAND_Y := 164.0

var player: Player


func before_each() -> void:
	var floor_platform: Platform = PlatformScene.instantiate()
	floor_platform.size = Vector2(4000, 40)
	floor_platform.position = Vector2(0, 200)
	add_child_autofree(floor_platform)
	player = PlayerScene.instantiate()
	player.position = Vector2(0, STAND_Y)
	add_child_autofree(player)
	await wait_physics_frames(10)


func after_each() -> void:
	for action in ["move_left", "move_right", "jump"]:
		Input.action_release(action)
	for group in ["damage_numbers", "hit_sparks", "arrows", "shurikens"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()


## Props sit on the floor: their origin is the middle of their bottom edge.
func _prop(kind: String, x: float) -> StaticBody2D:
	var prop: StaticBody2D = PROPS[kind].instantiate()
	prop.position = Vector2(x, 180)
	add_child_autofree(prop)
	return prop


func _hold(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _half_width(prop: StaticBody2D) -> float:
	return (prop.get_node("CollisionShape2D").shape as RectangleShape2D).size.x / 2.0


func test_props_are_solid_world_objects_in_the_cover_group() -> void:
	for kind in PROPS:
		var prop := _prop(kind, 500.0)
		assert_eq(prop.collision_layer, Combat.WORLD_LAYER, kind)
		assert_true(prop.is_in_group("cover"), kind)


func test_props_block_the_player() -> void:
	for kind in PROPS:
		player.respawn_at(Vector2(0, STAND_Y))
		var prop := _prop(kind, 100.0)
		_hold(&"move_right", true)
		await wait_seconds(0.6)
		_hold(&"move_right", false)
		assert_lte(player.position.x, 100.0 - _half_width(prop) - 16.0 + 1.0, kind)
		prop.free()


func test_player_can_stand_on_a_crate() -> void:
	var crate := _prop("crate", 100.0)
	player.respawn_at(Vector2(100, 100))
	await wait_seconds(0.5)
	assert_true(player.is_on_floor())
	assert_eq(player.standing_on(), crate)
	assert_almost_eq(player.position.y, 180.0 - 32.0 - 16.0, 1.0)


func test_crate_stops_arrows() -> void:
	var archer := _spawn_archer(300.0)
	await wait_seconds(archer.tuning.windup_time + 0.02)
	assert_eq(get_tree().get_nodes_in_group("arrows").size(), 1, "arrow in flight")
	_prop("crate", 150.0)
	await wait_seconds(0.9)
	assert_eq(player.health.hp, player.health.max_hp)


func test_hiding_behind_a_prop_keeps_the_archer_from_drawing() -> void:
	for kind in PROPS:
		var prop := _prop(kind, 150.0)
		var archer := _spawn_archer(300.0)
		var drew := false
		for i in 60:
			await wait_physics_frames(1)
			drew = drew or archer.brain.state != EnemyBrain.State.IDLE
		assert_false(drew, "%s hides the player" % kind)
		archer.free()
		prop.free()


func test_patrolling_samurai_turns_at_a_crate() -> void:
	player.respawn_at(Vector2(-1800, STAND_Y))
	_prop("crate", 1000.0)  # right face at 1016
	var samurai: Enemy = SamuraiScene.instantiate()
	samurai.position = Vector2(1040, STAND_Y)
	add_child_autofree(samurai)
	var lowest := samurai.position.x
	for i in 180:
		await wait_physics_frames(1)
		lowest = minf(lowest, samurai.position.x)
	assert_gte(lowest, 1016.0 + 14.0 - 1.0, "never walked into the crate")


func _spawn_archer(x: float) -> Enemy:
	var archer: Enemy = ArcherScene.instantiate()
	archer.position = Vector2(x, STAND_Y)
	add_child_autofree(archer)
	return archer
