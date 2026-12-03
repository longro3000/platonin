# ABOUTME: Integration tests for enemy movement with real physics: patrols, the samurai's long sight and chase,
# ABOUTME: patrols stopping at ledges and walls, patrolling where the player was lost, the archer, and the walk pose.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const SamuraiScene := preload("res://scenes/samurai.tscn")
const ArcherScene := preload("res://scenes/archer.tscn")
## Feet height shared by the player and enemies standing on a floor whose top is at y=180.
const STAND_Y := 164.0
## Half the enemy body width.
const HALF_WIDTH := 14.0

var player: Player


func after_each() -> void:
	for group in ["damage_numbers", "hit_sparks", "arrows", "shurikens"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()


## Floor top is at y=180.
func _floor(center_x: float, width: float) -> void:
	var platform: Platform = PlatformScene.instantiate()
	platform.size = Vector2(width, 40)
	platform.position = Vector2(center_x, 200)
	add_child_autofree(platform)


func _wall(center_x: float) -> void:
	var wall: Platform = PlatformScene.instantiate()
	wall.size = Vector2(40, 200)
	wall.position = Vector2(center_x, 80)
	add_child_autofree(wall)


func _spawn_player() -> void:
	await _spawn_player_at(0.0)


func _spawn_player_at(x: float) -> void:
	player = PlayerScene.instantiate()
	player.position = Vector2(x, STAND_Y)
	add_child_autofree(player)
	await wait_physics_frames(10)


func _spawn(scene: PackedScene, x: float) -> Enemy:
	var enemy: Enemy = scene.instantiate()
	enemy.position = Vector2(x, STAND_Y)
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


func test_samurai_patrols_its_post_when_player_is_out_of_sight() -> void:
	_floor(0, 4000)
	await _spawn_player()
	var samurai := _spawn(SamuraiScene, 1500.0)
	var span := await _track_x(samurai, 4.0)
	assert_gt(span[1] - span[0], 60.0, "samurai should walk back and forth")
	assert_gte(span[0], 1500.0 - samurai.tuning.patrol_distance - 4.0)
	assert_lte(span[1], 1500.0 + samurai.tuning.patrol_distance + 4.0)


func test_samurai_spots_the_player_600px_away_and_closes_in() -> void:
	_floor(0, 4000)
	await _spawn_player()
	var samurai := _spawn(SamuraiScene, 600.0)
	await wait_seconds(1.0)
	assert_lt(samurai.position.x, 600.0 - samurai.tuning.patrol_distance - 40.0)


func test_samurai_catches_up_and_slashes() -> void:
	_floor(0, 4000)
	await _spawn_player()
	var samurai := _spawn(SamuraiScene, 300.0)
	await wait_seconds(3.0)
	assert_lt(player.health.hp, player.health.max_hp)
	assert_lte(absf(samurai.position.x - player.position.x), samurai.tuning.attack_range + 40.0)


func test_samurai_patrol_stops_at_the_edge_of_its_platform() -> void:
	_floor(-1500, 400)  # player, far away: -1700..-1300
	_floor(600, 400)    # samurai: 400..800, posted near the left edge
	await _spawn_player_at(-1500.0)
	var samurai := _spawn(SamuraiScene, 430.0)
	var span := await _track_x(samurai, 3.0)
	assert_gte(span[0], 400.0 + HALF_WIDTH - 1.0, "never past the ledge")
	assert_gt(span[1], 430.0 + 20.0, "turned around and patrolled the other way")


func test_samurai_patrol_stops_at_a_wall() -> void:
	_floor(0, 4000)
	_wall(1500)  # wall face at x=1520
	await _spawn_player_at(-1500.0)
	var samurai := _spawn(SamuraiScene, 1550.0)
	var span := await _track_x(samurai, 3.0)
	assert_gte(span[0], 1520.0 + HALF_WIDTH - 1.0, "never into the wall")
	assert_gt(span[1], 1550.0 + 20.0, "turned around and patrolled the other way")


func test_samurai_patrols_where_it_lost_the_player() -> void:
	_floor(0, 4000)
	await _spawn_player()
	var samurai := _spawn(SamuraiScene, 400.0)
	await wait_seconds(1.0)
	assert_lt(samurai.position.x, 300.0, "chased first")
	player.respawn_at(Vector2(-1800, STAND_Y))
	await wait_physics_frames(2)
	var lost_x := samurai.position.x
	var span := await _track_x(samurai, 3.0)
	assert_lte(span[1], lost_x + samurai.tuning.patrol_distance + 4.0, "did not walk back to its old post")
	assert_gte(span[0], lost_x - samurai.tuning.patrol_distance - 4.0)


func test_samurai_plays_walk_pose_while_moving() -> void:
	_floor(0, 4000)
	await _spawn_player()
	var samurai := _spawn(SamuraiScene, 1500.0)
	await wait_physics_frames(5)
	assert_eq(samurai.get_node("Sprite").animation, &"walk")


func test_archer_patrols_when_player_is_out_of_sight() -> void:
	_floor(0, 4000)
	await _spawn_player()
	var archer := _spawn(ArcherScene, 1500.0)
	var span := await _track_x(archer, 4.0)
	assert_gt(span[1] - span[0], 40.0)
	assert_eq(archer.get_node("Sprite").animation, &"walk")


func test_archer_advances_on_a_seen_player_out_of_range() -> void:
	_floor(0, 4000)
	await _spawn_player()
	var archer := _spawn(ArcherScene, 460.0)
	await wait_seconds(1.0)
	assert_lt(archer.position.x, 460.0 - 40.0)
	assert_lte(archer.position.x - player.position.x, archer.tuning.sight_range)


func test_archer_backs_away_after_shooting_a_close_player() -> void:
	_floor(0, 4000)
	await _spawn_player()
	var archer := _spawn(ArcherScene, 90.0)
	await wait_seconds(archer.tuning.windup_time + archer.tuning.active_time + 0.6)
	assert_gt(archer.position.x, 90.0 + 30.0, "backs away to the right")
	assert_true(archer.get_node("Sprite").flip_h, "keeps facing the player (left) while backing away")


func test_archer_holds_ground_when_player_keeps_distance() -> void:
	_floor(0, 4000)
	await _spawn_player()
	var archer := _spawn(ArcherScene, 300.0)
	var span := await _track_x(archer, 2.5)
	assert_eq(span[0], 300.0)
	assert_eq(span[1], 300.0)
