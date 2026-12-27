# ABOUTME: Integration tests for the Super Guard in a small walled arena with the real player: a Hook from above hurts
# ABOUTME: and staggers him (not as he wakes); katana and dive strikes are blocked, shuriken chip, charges hit walls.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const GuardScene := preload("res://scenes/super_guard.tscn")
const MainScene := preload("res://scenes/main.tscn")
## The arena floor's top edge, its inner walls, and where Hopmaru stands on the floor.
const FLOOR_Y := 600.0
const LEFT := 0.0
const RIGHT := 1100.0
const STAND_Y := FLOOR_Y - 16.0
const GUARD_X := 600.0
const ACTIONS := ["move_left", "move_right", "move_up", "move_down", "jump", "dash", "slash", "throw", "hook"]

var boss: SuperGuard
var player: Player
var nodes: Array[Node] = []


func before_each() -> void:
	nodes.clear()
	_platform(Vector2((LEFT + RIGHT) / 2.0, FLOOR_Y + 20), Vector2(RIGHT - LEFT + 200, 40))
	_platform(Vector2(LEFT - 20, FLOOR_Y - 200), Vector2(40, 400))
	_platform(Vector2(RIGHT + 20, FLOOR_Y - 200), Vector2(40, 400))
	player = PlayerScene.instantiate()
	player.position = Vector2(200, STAND_Y)
	_add(player)
	boss = GuardScene.instantiate()
	boss.position = Vector2(GUARD_X, FLOOR_Y - SuperGuard.HALF_HEIGHT)
	_add(boss)
	boss.prepare(0, LEFT, RIGHT)
	watch_signals(boss)
	await wait_physics_frames(3)


func after_each() -> void:
	for action in ACTIONS:
		Input.action_release(action)
	for node in nodes:
		if is_instance_valid(node):
			node.free()
	for group in ["damage_numbers", "hit_sparks", "shurikens", "dash_shadows"]:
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


func _aura() -> GuardAura:
	return boss.get_node("GuardAura")


## Hopmaru standing on a one-way ledge the Hook sees through, his center `above` higher than the guard's and `beside`
## to the guard's right.
func _stand_on_ledge_above(above: float, beside: float) -> void:
	var ledge := StaticBody2D.new()
	ledge.collision_layer = Combat.WORLD_LAYER
	var stand := Vector2(boss.global_position.x + beside, boss.global_position.y - above)
	ledge.position = stand + Vector2(0, 16.0 + 8.0)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(80, 16)
	shape.shape = rect
	shape.one_way_collision = true
	ledge.add_child(shape)
	ledge.add_to_group(Player.SEE_THROUGH_GROUP)
	_add(ledge)
	player.respawn_at(stand)
	await wait_physics_frames(10)


## Holds Down and presses the Hook.
func _down_hook() -> void:
	player.learn_skill(&"hook")
	_send(&"move_down", true)
	await _tap(&"hook")
	await wait_physics_frames(1)


## Waits for the Hook's pull to reach him, up to a second.
func _wait_for_pull_to_end() -> void:
	var frames := 0
	while player.is_hook_pulling() and frames < 60:
		await wait_physics_frames(1)
		frames += 1


## The brightest his guard's block flash gets over the next `frames` frames.
func _peak_flash(frames: int) -> float:
	var peak := 0.0
	for i in frames:
		await wait_physics_frames(1)
		peak = maxf(peak, _aura().flash_amount())
	return peak


func _wait_for(state: SuperGuardBrain.State, seconds: float = 6.0) -> bool:
	var t := 0.0
	while boss.brain.state != state and t < seconds:
		await wait_physics_frames(1)
		t += 1.0 / 60.0
	return boss.brain.state == state


# --- body ---

func test_he_stands_on_the_floor_with_his_helmet_above_his_center() -> void:
	await wait_physics_frames(10)
	assert_almost_eq(boss.global_position.y + SuperGuard.HALF_HEIGHT, FLOOR_Y, 1.0)
	assert_lt(boss.helmet_top(), boss.global_position.y)
	assert_gt(STAND_Y, boss.helmet_top(), "Hopmaru on the floor is below his helmet's top")


func test_every_pose_has_its_frames() -> void:
	var frames: SpriteFrames = (boss.get_node("Visual/Sprite") as AnimatedSprite2D).sprite_frames
	for pose in [&"idle", &"walk", &"windup", &"charge", &"wall_stun", &"thrust", &"stagger", &"roar", &"defeated"]:
		assert_true(frames.has_animation(pose), "%s has frames" % pose)


# --- the Hook ---

func test_a_hook_from_above_hurts_and_staggers() -> void:
	boss.start_fight()
	boss.set_player_ledge_side(1)
	await _stand_on_ledge_above(150.0, 40.0)
	var hp := boss.health.hp
	await _down_hook()
	assert_true(player.is_hook_pulling(), "the Hook caught him")
	await _wait_for_pull_to_end()
	await wait_physics_frames(2)
	assert_eq(boss.health.hp, hp - player.combat.hook_strike_damage)
	assert_eq(player.combat.hook_strike_damage, 2)
	assert_eq(boss.brain.state, SuperGuardBrain.State.STAGGERED)


func test_a_hook_from_above_while_he_wakes_from_a_stagger_hurts_but_does_not_stop_his_charge() -> void:
	boss.start_fight()
	boss.set_player_ledge_side(1)
	await _stand_on_ledge_above(150.0, 40.0)
	boss.brain.stagger()
	var frames := 0
	while boss.brain.state != SuperGuardBrain.State.RECOVER and frames < 120:
		await wait_physics_frames(1)
		frames += 1
	assert_true(boss.brain.is_waking(), "he rests, waking from the stagger")
	var hp := boss.health.hp
	await _down_hook()
	assert_true(player.is_hook_pulling(), "the Hook caught him")
	await _wait_for_pull_to_end()
	await wait_physics_frames(2)
	assert_eq(boss.health.hp, hp - player.combat.hook_strike_damage, "the strike hurts him")
	assert_ne(boss.brain.state, SuperGuardBrain.State.STAGGERED, "but doesn't stagger him again")
	frames = 0
	while boss.brain.state != SuperGuardBrain.State.CHARGE and frames < 120:
		await wait_physics_frames(1)
		frames += 1
	assert_eq(boss.brain.state, SuperGuardBrain.State.CHARGE, "his wake-up charge comes")


func test_a_side_hook_is_blocked() -> void:
	player.respawn_at(Vector2(GUARD_X - 150.0, STAND_Y))
	await wait_physics_frames(5)
	boss.start_fight()
	var hp := boss.health.hp
	player.learn_skill(&"hook")
	await _tap(&"hook")
	await wait_physics_frames(1)
	assert_true(player.is_hook_pulling(), "the Hook caught him")
	await _wait_for_pull_to_end()
	assert_eq(boss.health.hp, hp, "no damage")
	assert_ne(boss.brain.state, SuperGuardBrain.State.STAGGERED, "not staggered")
	assert_gt(_aura().flash_amount(), 0.0, "his guard flashes")


func test_hook_caught_from_records_where_hopmaru_was_when_it_caught() -> void:
	await _stand_on_ledge_above(150.0, 40.0)
	var caught_at := player.global_position
	await _down_hook()
	assert_true(player.is_hook_pulling())
	assert_almost_eq(player.hook_caught_from(), caught_at, Vector2(2, 2))
	assert_lt(player.hook_caught_from().y, boss.helmet_top())


func test_the_hook_never_picks_him_once_defeated() -> void:
	var hurtbox: Area2D = boss.get_node("Hurtbox")
	assert_true(hurtbox.is_in_group("enemies"), "the Hook can pick him while he stands")
	for i in boss.health.max_hp:
		hurtbox.take_hit(1, 1.0)
	assert_true(boss.is_defeated())
	assert_false(hurtbox.is_in_group("enemies"))
	await _stand_on_ledge_above(150.0, 40.0)
	watch_signals(player)
	await _down_hook()
	assert_signal_not_emitted(player, "hooked")
	assert_false(player.is_hook_pulling())


# --- his guard ---

func test_katana_and_dive_strike_are_blocked() -> void:
	var hp := boss.health.hp
	# A slash from behind: he faces left, Hopmaru stands at his back and turns to face him.
	assert_eq(boss.facing(), -1.0)
	player.respawn_at(Vector2(GUARD_X + 50.0, STAND_Y))
	await wait_physics_frames(5)
	await _tap(&"move_left")
	await wait_physics_frames(1)
	assert_eq(player.facing(), -1.0)
	await _tap(&"slash")
	assert_gt(await _peak_flash(15), 0.0, "the slash struck his guard")
	assert_eq(boss.health.hp, hp, "the slash from behind is blocked")
	await wait_seconds(0.5)
	# A dive strike from above, straight onto his helmet.
	player.learn_skill(&"dive_strike")
	player.respawn_at(Vector2(GUARD_X, boss.global_position.y - 150.0))
	await wait_physics_frames(1)
	watch_signals(player)
	_send(&"move_down", true)
	await _tap(&"slash")
	assert_gt(await _peak_flash(40), 0.0, "the dive strike struck his guard")
	_send(&"move_down", false)
	assert_signal_emitted(player, "dive_struck")
	assert_eq(boss.health.hp, hp, "the dive strike is blocked")


func test_a_shuriken_chips_one() -> void:
	player.respawn_at(Vector2(GUARD_X - 150.0, STAND_Y))
	await wait_physics_frames(5)
	var hp := boss.health.hp
	await _tap(&"throw")
	await wait_seconds(0.5)
	assert_eq(boss.health.hp, hp - 1)


func test_a_staggered_guard_still_blocks_the_katana() -> void:
	player.respawn_at(Vector2(GUARD_X - 50.0, STAND_Y))
	await wait_physics_frames(5)
	boss.start_fight()
	boss.brain.stagger()
	assert_eq(boss.brain.state, SuperGuardBrain.State.STAGGERED)
	var hp := boss.health.hp
	await _tap(&"slash")
	assert_gt(await _peak_flash(15), 0.0, "the slash struck his guard")
	assert_eq(boss.health.hp, hp)
	assert_eq(boss.brain.state, SuperGuardBrain.State.STAGGERED)


# --- the charge ---

func test_a_charge_into_a_wall_emits_wall_struck_with_its_side() -> void:
	boss.start_fight()
	await wait_for_signal(boss.wall_struck, 6.0)
	assert_signal_emitted_with_parameters(boss, "wall_struck", [-1])
	assert_lt(boss.global_position.x, LEFT + 60.0, "he ran all the way to the left wall")
	assert_eq(player.health.hp, player.health.max_hp - (boss.tuning as SuperGuardTuning).charge_damage,
		"the charge costs charge_damage hearts")
	assert_eq((boss.tuning as SuperGuardTuning).charge_damage, 2)
	player.respawn_at(Vector2(RIGHT - 100.0, STAND_Y))
	await wait_for_signal(boss.wall_struck, 9.0)
	assert_signal_emitted_with_parameters(boss, "wall_struck", [1])
	assert_gt(boss.global_position.x, RIGHT - 60.0, "he ran all the way to the right wall")


# --- level checks over the "enemies" group ---

func test_level_enemy_checks_ignore_the_boss_hurtbox() -> void:
	var level: Level = MainScene.instantiate()
	add_child_autofree(level)
	var guard: SuperGuard = GuardScene.instantiate()
	guard.position = level.player.global_position + Vector2(300, 0)
	level.add_child(guard)
	await wait_physics_frames(2)
	assert_has(level.get_tree().get_nodes_in_group("enemies"), guard.get_node("Hurtbox"), "the Hook can pick him")
	var foes := LevelFoes.enemies(level.get_tree())
	assert_eq(foes.size(), 2, "the level's samurai and archer, not the boss hurtbox")
	# The scenery test's check: one samurai and one archer.
	var kinds := foes.map(func(enemy: Enemy) -> int: return enemy.tuning.attack_kind)
	assert_eq(kinds.count(EnemyTuning.AttackKind.MELEE), 1, "one samurai")
	assert_eq(kinds.count(EnemyTuning.AttackKind.RANGED), 1, "one archer")
