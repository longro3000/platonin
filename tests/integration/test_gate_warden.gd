# ABOUTME: Integration tests for the Gate Warden scene in a small walled arena with the real player: waiting for the
# ABOUTME: fight, the charge and its wall stun, armor, the roar, the slam's shockwaves, the sweep, harmless touch and defeat.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const WardenScene := preload("res://scenes/gate_warden.tscn")
## The arena floor's top edge, and its inner walls.
const FLOOR_Y := 600.0
const LEFT := 0.0
const RIGHT := 1100.0
## Height of Hopmaru's jump above the floor, from the movement tuning (a held jump peaks around 105px).
const JUMP_CLEARANCE := 100.0

var boss: GateWarden
var player: Player
var nodes: Array[Node] = []


func before_each() -> void:
	nodes.clear()
	_platform(Vector2((LEFT + RIGHT) / 2.0, FLOOR_Y + 20), Vector2(RIGHT - LEFT + 200, 40))
	_platform(Vector2(LEFT - 20, FLOOR_Y - 200), Vector2(40, 400))
	_platform(Vector2(RIGHT + 20, FLOOR_Y - 200), Vector2(40, 400))
	player = PlayerScene.instantiate()
	player.position = Vector2(200, FLOOR_Y - 16)
	_add(player)
	boss = WardenScene.instantiate()
	boss.position = Vector2(800, FLOOR_Y - GateWarden.HALF_HEIGHT)
	_add(boss)
	boss.prepare(0, LEFT, RIGHT)
	watch_signals(boss)
	await wait_physics_frames(3)


func after_each() -> void:
	for action in ["move_left", "move_right", "jump", "dash"]:
		Input.action_release(action)
	for node in nodes:
		if is_instance_valid(node):
			node.free()
	for group in ["damage_numbers", "hit_sparks", "shockwaves"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()


func _platform(center: Vector2, size: Vector2) -> void:
	var platform: Platform = PlatformScene.instantiate()
	platform.size = size
	platform.position = center
	_add(platform)


func _add(node: Node) -> void:
	add_child(node)
	nodes.append(node)


func _wait_for(state: WardenBrain.State, seconds: float = 6.0) -> bool:
	var t := 0.0
	while boss.brain.state != state and t < seconds:
		await wait_physics_frames(1)
		t += 1.0 / 60.0
	return boss.brain.state == state


func _shockwaves() -> Array[Node]:
	return get_tree().get_nodes_in_group("shockwaves")


func _hitbox(name: String) -> Hazard:
	return boss.get_node("AttackPivot/%s" % name) if boss.has_node("AttackPivot/%s" % name) else boss.get_node(name)


## How far above the floor a hitbox's top edge reaches.
func _top_above_floor(hitbox: Hazard) -> float:
	var shape: CollisionShape2D = hitbox.get_node("CollisionShape2D")
	var top := shape.global_position.y - (shape.shape as RectangleShape2D).size.y / 2.0
	return FLOOR_Y - top


# --- waiting ---

func test_he_stands_still_and_harmless_until_the_fight_starts() -> void:
	var x := boss.global_position.x
	player.respawn_at(boss.global_position)
	await wait_physics_frames(30)
	assert_eq(boss.global_position.x, x)
	assert_eq(player.health.hp, player.health.max_hp)


func test_starting_the_fight_sets_him_walking_toward_hopmaru() -> void:
	boss.start_fight()
	var x := boss.global_position.x
	await wait_physics_frames(20)
	assert_lt(boss.global_position.x, x)
	assert_eq(boss.facing(), -1.0)


func test_he_stands_on_the_floor_and_is_three_times_hopmaru() -> void:
	await wait_physics_frames(10)
	assert_almost_eq(boss.global_position.y + GateWarden.HALF_HEIGHT, FLOOR_Y, 1.0)
	var sprite: AnimatedSprite2D = boss.get_node("Visual/Sprite")
	var frame := sprite.sprite_frames.get_frame_texture(&"idle", 0)
	assert_eq(frame.get_height() * sprite.scale.y, 96.0)


# --- charge ---

func test_a_charge_runs_into_the_wall_and_stuns_him() -> void:
	boss.start_fight()
	assert_true(await _wait_for(WardenBrain.State.CHARGE))
	player.respawn_at(Vector2(1000, FLOOR_Y - 16))
	assert_true(await _wait_for(WardenBrain.State.STUNNED, 4.0), "stunned at the wall")
	assert_lt(boss.global_position.x, LEFT + 60.0, "he ran all the way to the left wall")


func test_a_charge_costs_hopmaru_a_heart() -> void:
	boss.start_fight()
	assert_true(await _wait_for(WardenBrain.State.CHARGE))
	await _wait_for(WardenBrain.State.STUNNED, 4.0)
	assert_eq(player.health.hp, player.health.max_hp - 1)


func test_a_charge_is_low_enough_to_jump_over_and_dashes_pass_through_it() -> void:
	var charge := _hitbox("ChargeHitbox")
	assert_lt(_top_above_floor(charge), JUMP_CLEARANCE - 20.0)
	assert_true(charge.dash_dodges)


func test_dashing_through_his_charge_is_safe() -> void:
	boss.start_fight()
	assert_true(await _wait_for(WardenBrain.State.CHARGE))
	while boss.global_position.x - player.global_position.x > 110.0:
		await wait_physics_frames(1)
	Input.action_press("move_right")
	Input.action_press("dash")
	await wait_physics_frames(1)
	Input.action_release("dash")
	await wait_physics_frames(20)
	Input.action_release("move_right")
	assert_gt(player.global_position.x, boss.global_position.x, "through to the far side")
	assert_eq(player.health.hp, player.health.max_hp)


# --- armor and health ---

func test_front_hits_are_halved_and_back_hits_are_not() -> void:
	boss.start_fight()
	await wait_physics_frames(2)
	var full := boss.health.hp
	boss.take_hit(2, 1.0)
	assert_eq(boss.health.hp, full - 1, "a hit travelling right meets his front")
	boss.take_hit(1, 1.0)
	assert_eq(boss.health.hp, full - 2, "rounded up, so a shuriken still counts")
	boss.take_hit(2, -1.0)
	assert_eq(boss.health.hp, full - 4, "his back takes it all")
	assert_signal_emitted_with_parameters(boss, "health_changed", [full - 4, boss.health.max_hp])


func test_he_shrugs_off_hits_before_the_fight() -> void:
	boss.take_hit(2, boss.facing())
	assert_eq(boss.health.hp, boss.health.max_hp)


func test_stunned_he_takes_full_damage_from_the_front() -> void:
	boss.start_fight()
	await _wait_for(WardenBrain.State.STUNNED, 6.0)
	var hp := boss.health.hp
	boss.take_hit(2, boss.facing() * -1.0)
	assert_eq(boss.health.hp, hp - 2)


func test_touching_him_is_harmless() -> void:
	boss.start_fight()
	await _wait_for(WardenBrain.State.STUNNED, 6.0)
	player.respawn_at(boss.global_position + Vector2(0, GateWarden.HALF_HEIGHT - 16))
	await wait_physics_frames(10)
	assert_eq(player.health.hp, player.health.max_hp - 1, "only the charge's heart while he is stunned")
	await _wait_for(WardenBrain.State.APPROACH, 3.0)
	player.respawn_at(boss.global_position + Vector2(0, GateWarden.HALF_HEIGHT - 16))
	await wait_physics_frames(10)
	assert_eq(player.health.hp, player.health.max_hp - 1, "walking into Hopmaru costs nothing")
	assert_null(boss.get_node_or_null("Contact"), "no touch hazard at all")


func test_half_health_makes_him_roar_into_phase_two() -> void:
	boss.start_fight()
	await wait_physics_frames(2)
	player.respawn_at(boss.global_position + Vector2(-150, GateWarden.HALF_HEIGHT - 16))
	boss.take_hit(boss.health.max_hp / 2, boss.facing())
	assert_signal_emitted_with_parameters(boss, "phase_changed", [2])
	assert_eq(boss.brain.state, WardenBrain.State.ROAR)
	var hp := boss.health.hp
	boss.take_hit(2, boss.facing())
	assert_eq(boss.health.hp, hp, "no damage while roaring")
	await wait_physics_frames(2)
	assert_lt(player.velocity.x, 0.0, "the roar pushes Hopmaru away")
	assert_eq(player.health.hp, player.health.max_hp, "without hurting him")


func test_lost_runs_make_him_tougher() -> void:
	boss.prepare(3, LEFT, RIGHT)
	assert_eq(boss.health.max_hp, 31)
	assert_eq(boss.health.hp, 31)


# --- slam ---

## Charges into the left wall, then (with Hopmaru moved far off to land_x, so he slams rather than sweeps) leaps.
func _slam(land_x: float = 700.0) -> void:
	boss.start_fight()
	await _wait_for(WardenBrain.State.STUNNED, 6.0)
	player.respawn_at(Vector2(land_x, FLOOR_Y - 16))
	assert_true(await _wait_for(WardenBrain.State.LEAP, 6.0), "he leaps")


func test_a_slam_lands_and_rolls_a_shockwave_each_way_along_the_floor() -> void:
	await _slam()
	player.respawn_at(Vector2(LEFT + 60, FLOOR_Y - 16))
	assert_true(await _wait_for(WardenBrain.State.SLAM_RECOVER, 2.0))
	await wait_physics_frames(2)
	var waves := _shockwaves()
	assert_eq(waves.size(), 2)
	var dirs := waves.map(func(w: Shockwave) -> float: return w.direction)
	assert_has(dirs, 1.0)
	assert_has(dirs, -1.0)
	for wave: Shockwave in waves:
		assert_almost_eq(wave.global_position.y, FLOOR_Y, 1.0)
		assert_lt(_top_above_floor(wave), 40.0, "low enough to jump")


func test_shockwaves_are_gone_once_they_reach_the_walls() -> void:
	await _slam()
	await _wait_for(WardenBrain.State.SLAM_RECOVER, 2.0)
	await wait_seconds((RIGHT - LEFT) / boss.warden_tuning.wave_speed + 0.3)
	assert_eq(_shockwaves().size(), 0)


func test_a_shockwave_costs_hopmaru_a_heart() -> void:
	await _slam()
	var hp := player.health.hp
	player.respawn_at(Vector2(boss.leap_target_x() - 300.0, FLOOR_Y - 16))
	await _wait_for(WardenBrain.State.SLAM_RECOVER, 2.0)
	await wait_seconds(1.5)
	assert_eq(player.health.hp, hp - 1)


# --- sweep ---

func test_close_up_his_sweep_reaches_hopmaru() -> void:
	player.respawn_at(Vector2(boss.global_position.x - 110, FLOOR_Y - 16))
	boss.start_fight()
	assert_true(await _wait_for(WardenBrain.State.SWEEP, 3.0))
	await wait_physics_frames(4)
	assert_eq(player.health.hp, player.health.max_hp - 1)


func test_the_sweep_reaches_as_far_as_tuned() -> void:
	var sweep := _hitbox("SweepHitbox")
	var shape: CollisionShape2D = sweep.get_node("CollisionShape2D")
	var far_edge := shape.position.x + (shape.shape as RectangleShape2D).size.x / 2.0
	assert_almost_eq(far_edge, boss.warden_tuning.sweep_reach, 1.0)


# --- defeat ---

func test_at_zero_health_he_is_defeated_and_harmless() -> void:
	boss.start_fight()
	await wait_physics_frames(2)
	boss.take_hit(999, boss.facing())
	await wait_physics_frames(2)
	boss.take_hit(999, boss.facing())
	assert_signal_emit_count(boss, "defeated", 1)
	assert_eq(boss.brain.state, WardenBrain.State.DEFEATED)
	assert_eq(boss.get_node("Visual/Sprite").animation, &"defeated")
	player.respawn_at(boss.global_position + Vector2(0, GateWarden.HALF_HEIGHT - 16))
	await wait_physics_frames(10)
	assert_eq(player.health.hp, player.health.max_hp)
