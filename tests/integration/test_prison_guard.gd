# ABOUTME: Integration tests for the prison guard with the real player and floor: two katana hits, a 110px spear, packs
# ABOUTME: of three that take turns, keep their spacing and notice Hopmaru together, the Hook staggering one, start facing.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const GuardScene := preload("res://scenes/prison_guard.tscn")
const FLOOR_TOP := 180.0
const ON_FLOOR_Y := FLOOR_TOP - 16.0
const FRONT_X := 400.0
## Hopmaru starts this far ahead (to the left) of the pack's front guard.
const PLAYER_GAP := 100.0
const BUSY := [EnemyBrain.State.WINDUP, EnemyBrain.State.ATTACK, EnemyBrain.State.RECOVER]

## Stands in for a level: the floor, Hopmaru and the guards are all its direct children, as in a real level.
var level: Node2D
var player: Player


func before_each() -> void:
	level = Node2D.new()
	add_child_autofree(level)
	var ground: Platform = PlatformScene.instantiate()
	ground.size = Vector2(4000, 40)
	ground.position = Vector2(FRONT_X, FLOOR_TOP + 20.0)
	level.add_child(ground)
	player = PlayerScene.instantiate()
	player.position = Vector2(FRONT_X - PLAYER_GAP, ON_FLOOR_Y)
	level.add_child(player)
	await wait_physics_frames(10)


func after_each() -> void:
	for action in ["move_left", "move_right", "jump", "dash", "slash", "hook"]:
		Input.action_release(action)
	for group in ["damage_numbers", "hit_sparks"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()


## A pack of three guards in a line, GUARD_SPACING apart, the front one at front_x and the rest behind him (the
## other way from facing). setup, if given, adjusts each guard's own tuning copy before he enters the level.
func _pack(pack: StringName, front_x: float = FRONT_X, facing: float = -1.0, setup := Callable()) -> Array[PrisonGuard]:
	var guards: Array[PrisonGuard] = []
	for i in 3:
		guards.append(_guard(pack, front_x - facing * PrisonGuard.GUARD_SPACING * i, facing, setup))
	return guards


func _guard(pack: StringName, x: float, facing: float = -1.0, setup := Callable()) -> PrisonGuard:
	var guard: PrisonGuard = GuardScene.instantiate()
	guard.tuning = guard.tuning.duplicate()
	if setup.is_valid():
		setup.call(guard.tuning)
	guard.pack = pack
	guard.start_facing = facing
	guard.position = Vector2(x, ON_FLOOR_Y)
	level.add_child(guard)
	return guard


## Guards who stand their ground: no patrol, no stepping in, so where they stand is where the test put them.
func _stand_still(tuning: EnemyTuning) -> void:
	tuning.patrol_distance = 0.0
	tuning.chase_speed = 0.0


func _busy(guards: Array[PrisonGuard]) -> Array[PrisonGuard]:
	return guards.filter(func(guard: PrisonGuard) -> bool:
		return is_instance_valid(guard) and not guard.health.is_dead() and guard.brain.state in BUSY)


## Waits up to seconds for one of guards to wind up, and returns him (null if none did).
func _await_wind_up(guards: Array[PrisonGuard], seconds: float) -> PrisonGuard:
	var frames := 0
	while frames < int(seconds * 60.0):
		for guard in guards:
			if is_instance_valid(guard) and not guard.health.is_dead() \
					and guard.brain.state == EnemyBrain.State.WINDUP:
				return guard
		await wait_physics_frames(1)
		frames += 1
	return null


func test_two_katana_hits_fell_a_guard() -> void:
	var front: PrisonGuard = _pack(&"A")[0]
	await wait_physics_frames(3)
	assert_false(front.is_unaware(), "he has seen Hopmaru, so no sneak attack")
	var katana := player.combat.slash_damage
	Combat.melee_hit(front, katana, 1.0, &"slash")
	assert_false(front.health.is_dead(), "one katana hit leaves him standing")
	Combat.melee_hit(front, katana, 1.0, &"slash")
	assert_true(front.health.is_dead(), "the second fells him")


func test_a_sneak_attack_fells_him_at_once() -> void:
	var front: PrisonGuard = _pack(&"A", FRONT_X, 1.0)[0]
	await wait_physics_frames(3)
	assert_true(front.is_unaware(), "facing away, he hasn't seen Hopmaru")
	Combat.melee_hit(front, player.combat.slash_damage, 1.0, &"slash")
	assert_true(front.health.is_dead())


func test_his_spear_reaches_110px() -> void:
	# Reaching for him from 125px (an attack range stretched just for this), the spear itself falls short.
	var far := _guard(&"A", player.position.x + 125.0, -1.0, func(tuning: EnemyTuning) -> void:
		_stand_still(tuning)
		tuning.attack_range = 200.0)
	var shape: CollisionShape2D = far.get_node("AttackPivot/AttackHitbox/CollisionShape2D")
	var reach := shape.position.x + (shape.shape as RectangleShape2D).size.x / 2.0
	assert_almost_eq(reach, 110.0, 0.01, "the spear's hitbox ends 110px ahead of him")
	assert_not_null(await _await_wind_up([far], 0.5), "he winds up")
	await wait_seconds(far.tuning.windup_time + far.tuning.active_time + 0.1)
	assert_eq(far.brain.state, EnemyBrain.State.RECOVER, "he thrust")
	assert_eq(player.health.hp, player.health.max_hp, "at 125px the thrust falls short")
	far.free()
	var near := _guard(&"A", player.position.x + 105.0, -1.0, _stand_still)
	await wait_seconds(near.tuning.windup_time + near.tuning.active_time + 0.1)
	assert_eq(player.health.hp, player.health.max_hp - near.tuning.damage, "at 105px the thrust lands")


func test_only_one_guard_in_a_pack_attacks_at_a_time() -> void:
	player.unhurtable = true
	player.position.x = FRONT_X - 30.0
	var guards := _pack(&"A", FRONT_X, -1.0, _stand_still)
	await wait_physics_frames(1)
	for guard in guards:
		assert_true(guard.brain.in_reach(player.global_position - guard.global_position), "all three in reach")
	var took_a_turn := {}
	var worst := 0
	for frame in 180:
		await wait_physics_frames(1)
		var busy := _busy(guards)
		worst = maxi(worst, busy.size())
		for guard in busy:
			took_a_turn[guard] = true
	assert_eq(worst, 1, "never two guards winding up, thrusting or recovering together")
	assert_gte(took_a_turn.size(), 2, "the turn passes from guard to guard")


func test_packmates_never_bunch_up_while_chasing() -> void:
	player.unhurtable = true
	player.position.x = FRONT_X - 300.0
	var guards := _pack(&"A")
	var closest := INF
	for frame in 180:
		await wait_physics_frames(1)
		for i in guards.size():
			for j in range(i + 1, guards.size()):
				closest = minf(closest, absf(guards[i].global_position.x - guards[j].global_position.x))
	assert_lt(guards[0].global_position.x, FRONT_X - 100.0, "the pack chased Hopmaru")
	assert_gt(closest, 32.0, "packmates keep their spacing")


func test_when_one_notices_hopmaru_the_whole_pack_does() -> void:
	# Only the front guard faces Hopmaru; the two behind him face away from the start, so they can't spot him.
	var guards: Array[PrisonGuard] = [
		_guard(&"A", FRONT_X, -1.0, _stand_still),
		_guard(&"A", FRONT_X + PrisonGuard.GUARD_SPACING, 1.0, _stand_still),
		_guard(&"A", FRONT_X + PrisonGuard.GUARD_SPACING * 2.0, 1.0, _stand_still),
	]
	for guard in [guards[1], guards[2]]:
		assert_gt(guard.facing(), 0.0, "he faces away from Hopmaru")
		assert_false(guard.brain.notices(player.global_position - guard.global_position, guard.facing()),
			"facing away, he couldn't spot Hopmaru himself")
	assert_true(guards[0].brain.notices(player.global_position - guards[0].global_position, guards[0].facing()),
		"the front guard can")
	await wait_physics_frames(1)
	for guard in guards:
		assert_false(guard.is_unaware(), "the front guard spotted him, so the whole pack knows")


func test_a_fallen_turn_holder_lets_the_next_guard_strike() -> void:
	player.unhurtable = true
	player.position.x = FRONT_X - 30.0
	var guards := _pack(&"A", FRONT_X, -1.0, _stand_still)
	var holder := await _await_wind_up(guards, 0.5)
	assert_not_null(holder, "one guard takes the turn")
	Combat.melee_hit(holder, 99, 1.0, &"slash")
	assert_true(holder.health.is_dead())
	var others := guards.filter(func(guard: PrisonGuard) -> bool: return guard != holder)
	var next := await _await_wind_up(others, holder.tuning.windup_time + 0.1)
	assert_not_null(next, "the turn passes on to a living guard")


func test_another_pack_takes_its_own_turns() -> void:
	player.unhurtable = true
	var pack_a := _pack(&"A", FRONT_X, -1.0, _stand_still)
	var pack_b := _guard(&"B", player.position.x - 60.0, 1.0, _stand_still)
	var both := false
	for frame in 60:
		await wait_physics_frames(1)
		var a_winding := pack_a.any(func(guard: PrisonGuard) -> bool:
			return guard.brain.state == EnemyBrain.State.WINDUP)
		if a_winding and pack_b.brain.state == EnemyBrain.State.WINDUP:
			both = true
			break
	assert_true(both, "pack B's guard winds up while pack A's does")


func test_hooking_the_front_guard_staggers_him_and_a_slash_finishes_him() -> void:
	player.position.x = FRONT_X - 150.0
	var guards := _pack(&"A", FRONT_X, -1.0, _stand_still)
	var front := guards[0]
	await wait_physics_frames(3)
	assert_false(front.is_unaware(), "the pack has seen Hopmaru")
	player.learn_skill(&"hook")
	Input.action_press("hook")
	await wait_physics_frames(1)
	Input.action_release("hook")
	var frames := 0
	while front.health.hp == front.health.max_hp and frames < 60:
		await wait_physics_frames(1)
		frames += 1
	assert_eq(front.health.hp, front.health.max_hp - player.combat.hook_strike_damage, "the Hook strike wounds him")
	assert_eq(front.brain.state, EnemyBrain.State.RECOVER, "and staggers him")
	# He bounces off and lands; then he walks back in and slashes.
	frames = 0
	while not player.is_on_floor() and frames < 60:
		await wait_physics_frames(1)
		frames += 1
	assert_eq(player.health.hp, player.health.max_hp, "the bounce off him leaves Hopmaru unhurt")
	frames = 0
	while front.global_position.x - player.global_position.x > 40.0 and frames < 60:
		Input.action_press("move_right")
		await wait_physics_frames(1)
		frames += 1
	Input.action_release("move_right")
	assert_eq(front.brain.state, EnemyBrain.State.RECOVER, "still staggered as Hopmaru closes in")
	Input.action_press("slash")
	await wait_physics_frames(2)
	Input.action_release("slash")
	await wait_physics_frames(3)
	assert_true(front.health.is_dead(), "a slash finishes him")
	assert_eq(player.health.hp, player.health.max_hp, "and no spear touched Hopmaru")


func test_he_faces_his_start_facing() -> void:
	var guard := _guard(&"A", FRONT_X, 1.0)
	await wait_physics_frames(1)
	assert_gt(guard.facing(), 0.0)
	await wait_physics_frames(10)
	assert_gt(guard.facing(), 0.0, "his patrol sets off the way he faces")


func test_jumping_over_the_pack_leaves_him_unhurt_when_timed() -> void:
	player.position.x = FRONT_X - 150.0
	var guards := _pack(&"A")
	await wait_physics_frames(1)
	var back := guards[2]
	Input.action_press("move_right")
	Input.action_press("jump")
	var landed := false
	for frame in 180:
		await wait_physics_frames(1)
		if frame == 20:
			Input.action_release("jump")
		if player.is_on_floor() and player.global_position.x > back.global_position.x + 30.0:
			landed = true
			break
	Input.action_release("move_right")
	assert_true(landed, "he lands behind the whole pack")
	assert_eq(player.health.hp, player.health.max_hp, "and no spear touched him")
