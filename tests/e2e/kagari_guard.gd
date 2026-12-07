# ABOUTME: End-to-end test of Kagari's guard in 3-7 with real keys: J beside him on his wall says BLOCK and does nothing;
# ABOUTME: then up on the left ledge, a short hop + J as his last arc swings in strikes him and costs Hopmaru no heart.
extends SceneTree

const LEVEL_PATH := "res://scenes/levels/level_3_7.tscn"
const E2E_SAVE := "user://e2e_progress.cfg"
const MAX_FRAMES := 1500
## On the right ledge, beside the wall he clings to.
const START_AT := Vector2(1590, 654)
## Where to stand on the left ledge: under the arc of his last ring, just wall-side of its bottom.
const LEFT_LEDGE_SPOT := 1050.0
## Jump up onto the left ledge from this x, running left.
const CLIMB_FROM := 1270.0
## Hop once his swing is this close sideways (a short hop: a full jump sails over his arc); slash once he is within
## the jump slash's reach of Hopmaru's center, his own half-width included.
const JUMP_LEAD := 100.0
const SHORT_HOP_FRAMES := 3
const SLASH_SLACK := 14.0
## Frames Space is held for a full-height jump (a short press makes a short hop).
const FULL_JUMP_FRAMES := 18
## Hopmaru's center standing on the arena's ledges.
const ON_LEDGE_Y := 654.0

enum Step { WAIT_CONTROLS, FACE_HIM, SLASH, CHECK_BLOCK, RUN_LEFT, CLIMB, SETTLE, WAIT_SWING, MEET_HIM, AIRBORNE, CHECK_HIT }

var _progress: ProgressStore
var _level: Level
var _boss: CanopyHook
var _frame := 0
var _step := Step.WAIT_CONTROLS
var _step_frames := 0
var _boss_hp := 0
var _hearts := 0
var _finished := false


func _initialize() -> void:
	_progress = root.get_node("Progress")
	_progress.use_file(E2E_SAVE, true)
	_level = load(LEVEL_PATH).instantiate()
	root.add_child(_level)
	current_scene = _level


func _physics_process(_delta: float) -> bool:
	if _finished:
		return true
	if not is_instance_valid(_level):
		return _fail("Hopmaru lost the run")
	_frame += 1
	_step_frames += 1
	var player := _level.player
	if _frame == 1:
		_boss = _level.boss_arena.boss() as CanopyHook
		player.respawn_at(START_AT)
	match _step:
		Step.WAIT_CONTROLS:
			if player.controls_enabled and _boss.brain.state == KagariBrain.State.CLING:
				_press(KEY_D, true)
				_go(Step.FACE_HIM)
		Step.FACE_HIM:
			if _step_frames >= 2:
				_press(KEY_D, false)
				_boss_hp = _boss.health.hp
				var guard := _boss.get_node("GuardAura") as GuardAura
				if not guard.visible:
					return _fail("his guard should show while he clings")
				_press(KEY_J, true)
				_go(Step.SLASH)
		Step.SLASH:
			if _step_frames >= 2:
				_press(KEY_J, false)
				_go(Step.CHECK_BLOCK)
		Step.CHECK_BLOCK:
			if _step_frames >= 4:
				if _boss.health.hp != _boss_hp:
					return _fail("a ground slash should do nothing, his hp went %d -> %d" % [_boss_hp, _boss.health.hp])
				if not _block_shown():
					return _fail("a ground slash on his guard should say BLOCK")
				_press(KEY_A, true)
				_go(Step.RUN_LEFT)
		Step.RUN_LEFT:
			if player.global_position.x <= CLIMB_FROM and player.is_on_floor():
				_press(KEY_SPACE, true)
				_go(Step.CLIMB)
		Step.CLIMB:
			if _step_frames == FULL_JUMP_FRAMES:
				_press(KEY_SPACE, false)
			if player.global_position.x <= LEFT_LEDGE_SPOT:
				_press(KEY_A, false)
				_go(Step.SETTLE)
		Step.SETTLE:
			if player.is_on_floor() and _step_frames > 10:
				if absf(player.global_position.y - ON_LEDGE_Y) > 1.0:
					return _fail("Hopmaru should have climbed onto the left ledge, he is at %s" % player.global_position)
				_press(KEY_D, true)
				_go(Step.WAIT_SWING)
		Step.WAIT_SWING:
			if _step_frames == 2:
				_press(KEY_D, false)
			if _boss.brain.is_swinging() and _boss.brain.rope_anchor() == _level.get_node("RingLeft").anchor():
				if player.health.is_invulnerable():
					return _fail("Hopmaru should meet the swing unhurt; a star hit him on the way")
				_boss_hp = _boss.health.hp
				_hearts = player.health.hp
				_go(Step.MEET_HIM)
		Step.MEET_HIM:
			if _boss.global_position.x - player.global_position.x < JUMP_LEAD:
				_press(KEY_SPACE, true)
				_go(Step.AIRBORNE)
		Step.AIRBORNE:
			if _step_frames == SHORT_HOP_FRAMES:
				_press(KEY_SPACE, false)
			if _boss.global_position.distance_to(player.global_position) < player.combat.spin_radius + SLASH_SLACK:
				_press(KEY_J, true)
				_go(Step.CHECK_HIT)
		Step.CHECK_HIT:
			if _step_frames == 2:
				_press(KEY_J, false)
			if not _boss.brain.is_swinging():
				if _boss.health.hp != _boss_hp - player.combat.spin_damage:
					return _fail("the jump slash should strike him mid-swing, his hp went %d -> %d" % [_boss_hp,
						_boss.health.hp])
				if player.health.hp != _hearts:
					return _fail("struck, his swing should not hurt Hopmaru (hearts %d -> %d)" % [_hearts,
						player.health.hp])
				print("E2E PASS: J on Kagari's wall said BLOCK; Space + J met his swing, struck him and cost no heart")
				_finish(0)
	if _frame > MAX_FRAMES and not _finished:
		_fail("timed out at step %s" % Step.keys()[_step])
	return false


func _go(next: Step) -> void:
	_step = next
	_step_frames = 0


func _block_shown() -> bool:
	for label in root.get_tree().get_nodes_in_group("damage_numbers"):
		if (label as Label).text == "BLOCK":
			return true
	return false


func _press(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


func _fail(reason: String) -> bool:
	if not _finished:
		printerr("E2E FAIL: " + reason)
		_finish(1)
	return true


func _finish(code: int) -> void:
	_finished = true
	_progress.clear()
	quit(code)
