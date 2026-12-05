# ABOUTME: Integration tests for enemy line of sight: enemies spot Hopmaru only on their own platform with nothing solid
# ABOUTME: in between (other enemies don't count), and patrol from wherever they lose sight of him.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const SamuraiScene := preload("res://scenes/samurai.tscn")
const ArcherScene := preload("res://scenes/archer.tscn")
## Feet height for the player and enemies standing on a floor whose top is at y=180.
const STAND_Y := 164.0

var player: Player
var main_floor: Platform


func after_each() -> void:
	for action in ["move_left", "move_right", "jump"]:
		Input.action_release(action)
	for group in ["damage_numbers", "hit_sparks", "arrows", "shurikens"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()


## A platform whose top edge is at top_y.
func _platform(center_x: float, width: float, top_y: float = 180.0, height: float = 40.0) -> Platform:
	var platform: Platform = PlatformScene.instantiate()
	platform.size = Vector2(width, height)
	platform.position = Vector2(center_x, top_y + height / 2.0)
	add_child_autofree(platform)
	return platform


## A 60x60 block resting on the main floor, tall enough to hide behind.
func _block(center_x: float) -> Platform:
	return _platform(center_x, 60, 120, 60)


func _spawn_player(x: float = 0.0, y: float = STAND_Y) -> void:
	player = PlayerScene.instantiate()
	player.position = Vector2(x, y)
	add_child_autofree(player)
	await wait_physics_frames(10)


func _spawn(scene: PackedScene, x: float, y: float = STAND_Y) -> Enemy:
	var enemy: Enemy = scene.instantiate()
	enemy.position = Vector2(x, y)
	add_child_autofree(enemy)
	return enemy


## Returns [min_x, max_x] the enemy reached over the given time.
func _track_x(enemy: Enemy, seconds: float) -> Array[float]:
	var lo := enemy.position.x
	var hi := enemy.position.x
	for i in int(seconds * 60.0):
		await wait_physics_frames(1)
		lo = minf(lo, enemy.position.x)
		hi = maxf(hi, enemy.position.x)
	return [lo, hi]


func test_spots_player_on_its_own_platform() -> void:
	main_floor = _platform(0, 4000)
	await _spawn_player()
	var samurai := _spawn(SamuraiScene, 500.0)
	await wait_seconds(1.0)
	assert_lt(samurai.position.x, 500.0 - samurai.tuning.patrol_distance - 40.0, "chased the player")


func test_ignores_player_on_another_platform_at_the_same_height() -> void:
	_platform(0, 400)      # player: -200..200
	_platform(600, 600)    # samurai: 300..900
	await _spawn_player()
	var samurai := _spawn(SamuraiScene, 500.0)
	var span := await _track_x(samurai, 2.0)
	assert_gte(span[0], 500.0 - samurai.tuning.patrol_distance - 4.0, "kept patrolling its post")


func test_ignores_player_on_a_ledge_above_within_sight() -> void:
	main_floor = _platform(0, 4000)
	_platform(250, 120, 120)  # ledge top at y=120, 60px above the floor
	await _spawn_player(250.0, 104.0)
	var samurai := _spawn(SamuraiScene, 500.0)
	var span := await _track_x(samurai, 2.0)
	assert_gte(span[0], 500.0 - samurai.tuning.patrol_distance - 4.0)


func test_object_between_them_hides_the_player() -> void:
	main_floor = _platform(0, 4000)
	_block(250.0)
	await _spawn_player()
	var samurai := _spawn(SamuraiScene, 500.0)
	var span := await _track_x(samurai, 2.0)
	assert_gte(span[0], 500.0 - samurai.tuning.patrol_distance - 4.0)


func test_other_enemies_do_not_hide_the_player() -> void:
	main_floor = _platform(0, 4000)
	await _spawn_player()
	var archer: Enemy = ArcherScene.instantiate()
	archer.tuning = archer.tuning.duplicate()
	archer.tuning.sight_range = 0.0  # stands still between them, never shoots
	archer.tuning.patrol_distance = 0.0
	archer.position = Vector2(250, STAND_Y)
	add_child_autofree(archer)
	var samurai := _spawn(SamuraiScene, 500.0)
	await wait_seconds(1.0)
	assert_lt(samurai.position.x, 500.0 - samurai.tuning.patrol_distance - 40.0)


func test_ducking_behind_an_object_makes_it_patrol_where_it_lost_sight() -> void:
	main_floor = _platform(0, 4000)
	await _spawn_player()
	var samurai := _spawn(SamuraiScene, 600.0)
	await wait_seconds(1.0)
	assert_lt(samurai.position.x, 500.0, "chasing")
	_block(200.0)  # now between them
	await wait_physics_frames(2)
	var lost_x := samurai.position.x
	var span := await _track_x(samurai, 3.0)
	assert_gte(span[0], lost_x - samurai.tuning.patrol_distance - 4.0, "did not keep chasing")
	assert_lte(span[1], lost_x + samurai.tuning.patrol_distance + 4.0, "did not walk back to its old post")
	assert_gt(span[1] - span[0], 40.0, "back to patrolling")


func test_archer_never_draws_on_a_hidden_player() -> void:
	main_floor = _platform(0, 4000)
	_block(150.0)
	await _spawn_player()
	var archer := _spawn(ArcherScene, 300.0)
	var drew := false
	for i in 90:
		await wait_physics_frames(1)
		drew = drew or archer.brain.state != EnemyBrain.State.IDLE
	assert_false(drew, "the block hides the player, so the archer never winds up")


func test_player_counts_as_on_its_platform_while_jumping() -> void:
	main_floor = _platform(0, 4000)
	await _spawn_player()
	assert_eq(player.standing_on(), main_floor)
	var jump := InputEventAction.new()
	jump.action = &"jump"
	jump.pressed = true
	Input.parse_input_event(jump)
	Input.flush_buffered_events()
	await wait_physics_frames(10)
	assert_false(player.is_on_floor())
	assert_eq(player.standing_on(), main_floor)


func test_keeps_chasing_a_player_who_jumps_on_its_platform() -> void:
	main_floor = _platform(0, 4000)
	await _spawn_player()
	var samurai := _spawn(SamuraiScene, 500.0)
	await wait_seconds(0.3)
	var jump := InputEventAction.new()
	jump.action = &"jump"
	jump.pressed = true
	Input.parse_input_event(jump)
	Input.flush_buffered_events()
	var start := samurai.position.x
	await wait_seconds(0.4)
	assert_lt(samurai.position.x, start - 40.0)
