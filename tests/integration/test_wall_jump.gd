# ABOUTME: Integration tests for wall slides and wall jumps with real physics: pressing into a wall slows the fall,
# ABOUTME: and bouncing between the two walls of a shaft climbs it. Only level geometry counts as a wall.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const SamuraiScene := preload("res://scenes/samurai.tscn")
const ACTIONS := ["move_left", "move_right", "jump"]
## Distance between the two walls' faces, as in the chapter 2 shafts.
const SHAFT := 112.0

var player: Player


func after_each() -> void:
	for action in ACTIONS:
		Input.action_release(action)


func _block(center: Vector2, size: Vector2) -> Platform:
	var platform: Platform = PlatformScene.instantiate()
	platform.size = size
	platform.position = center
	add_child_autofree(platform)
	return platform


## Floor along y=200, a left wall whose face is at x=0 and a right wall whose face is at x=SHAFT, 1000px tall.
func _shaft() -> void:
	_block(Vector2(SHAFT / 2.0, 220), Vector2(600, 40))
	_block(Vector2(-40, -300), Vector2(80, 1000))
	_block(Vector2(SHAFT + 40, -300), Vector2(80, 1000))


func _spawn(at: Vector2) -> void:
	player = PlayerScene.instantiate()
	player.position = at
	add_child_autofree(player)
	await wait_physics_frames(2)


func _send(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func test_pressing_into_a_wall_slows_the_fall() -> void:
	_block(Vector2(40, 0), Vector2(80, 1200))  # wall face at x=0
	await _spawn(Vector2(-17, -400))
	_send(&"move_right", true)
	await wait_seconds(0.5)
	assert_eq(player.wall_side(), 1.0)
	assert_lt(player.velocity.y, 200.0)
	assert_eq(player.get_node("Sprite").animation, &"wall_slide")


## Holds jump from each wall jump until the next wall (a fresh press each time), steering for the far wall.
func test_bouncing_between_shaft_walls_climbs_it() -> void:
	_shaft()
	await _spawn(Vector2(SHAFT / 2.0, 180))
	var start_y := player.global_position.y
	var toward := -1.0
	_send(&"move_left", true)
	var highest := start_y
	for frame in 240:
		await wait_physics_frames(1)
		highest = minf(highest, player.global_position.y)
		if player.wall_side() == toward:
			_send(&"move_left" if toward < 0.0 else &"move_right", false)
			toward = -toward
			_send(&"move_left" if toward < 0.0 else &"move_right", true)
			_send(&"jump", false)
			_send(&"jump", true)
		elif player.is_on_floor() and frame > 2 and frame < 10:
			_send(&"jump", true)
	assert_lt(highest, start_y - 400.0, "climbed %.0fpx" % (start_y - highest))


func test_a_wall_jump_kicks_away_from_the_wall() -> void:
	_block(Vector2(40, 0), Vector2(80, 1200))
	await _spawn(Vector2(-17, -400))
	_send(&"move_right", true)
	await wait_seconds(0.2)
	_send(&"jump", true)
	await wait_physics_frames(3)
	assert_lt(player.velocity.x, 0.0)
	assert_lt(player.velocity.y, 0.0)


func test_an_enemy_is_not_a_wall() -> void:
	_block(Vector2(0, 220), Vector2(800, 40))
	var samurai: Node2D = SamuraiScene.instantiate()
	samurai.position = Vector2(60, 200)
	add_child_autofree(samurai)
	await _spawn(Vector2(0, 100))
	_send(&"move_right", true)
	for i in 30:
		await wait_physics_frames(1)
		assert_eq(player.wall_side(), 0.0)
