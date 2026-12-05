# ABOUTME: Integration tests for enemies riding moving platforms: a foe is carried along with its platform, patrols
# ABOUTME: around a home that travels with it, never falls off, and spots Hopmaru riding the same platform.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const SamuraiScene := preload("res://scenes/samurai.tscn")
const ArcherScene := preload("res://scenes/archer.tscn")

## A raft 280px wide, its top at y=480, sliding 300px right and back.
const RAFT_TOP := 480.0
const RAFT_WIDTH := 280.0
const RAFT_TRAVEL := 300.0

var raft: Platform


func before_each() -> void:
	raft = PlatformScene.instantiate()
	raft.size = Vector2(RAFT_WIDTH, 32)
	raft.position = Vector2(0, RAFT_TOP + 16)
	raft.travel = Vector2(RAFT_TRAVEL, 0)
	raft.travel_speed = 120.0
	raft.end_pause = 0.3
	add_child_autofree(raft)


func _foe(scene: PackedScene, offset_x: float = 0.0) -> Enemy:
	var foe: Enemy = scene.instantiate()
	foe.position = Vector2(offset_x, RAFT_TOP - 16)
	add_child_autofree(foe)
	return foe


func test_a_foe_is_carried_along_with_its_platform() -> void:
	var archer := _foe(ArcherScene)
	await wait_physics_frames(2)
	var offset := archer.global_position.x - raft.global_position.x
	await wait_seconds(1.5)
	assert_gt(raft.global_position.x, 100.0, "the raft has moved")
	var patrol: float = archer.tuning.patrol_distance
	assert_almost_eq(archer.global_position.x - raft.global_position.x, offset, patrol + 1.0,
		"still within its patrol of where it stood on the raft")
	assert_almost_eq(archer.brain.home_x - raft.global_position.x, offset, 1.0, "its patrol home rides along")


func test_a_patrolling_foe_stays_on_its_platform_for_a_whole_trip() -> void:
	var samurai := _foe(SamuraiScene)
	var t := 0.0
	var cycle := 2.0 * (RAFT_TRAVEL / raft.travel_speed + raft.end_pause)
	while t < cycle:
		await wait_physics_frames(1)
		t += 1.0 / 60.0
		var rect := raft.world_rect()
		assert_between(samurai.global_position.x, rect.position.x, rect.end.x, "on the raft at t=%.2f" % t)
		if samurai.global_position.x < rect.position.x or samurai.global_position.x > rect.end.x:
			return
	assert_almost_eq(samurai.global_position.y, RAFT_TOP - 16, 0.5, "standing on it, never falling")


func test_a_foe_spots_hopmaru_riding_the_same_platform() -> void:
	var samurai := _foe(SamuraiScene, 80.0)
	var player: Player = PlayerScene.instantiate()
	player.position = Vector2(-60, RAFT_TOP - 16)
	add_child_autofree(player)
	var struck := false
	var t := 0.0
	while t < 2.0 and not struck:
		await wait_physics_frames(1)
		t += 1.0 / 60.0
		struck = samurai.brain.state != EnemyBrain.State.IDLE
	assert_eq(player.standing_on(), raft)
	assert_true(struck, "it saw him, closed in and wound up a strike")
