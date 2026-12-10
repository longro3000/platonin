# ABOUTME: End-to-end test of the temple monk with real keys: J from his front says BLOCK and does nothing; I hooks him,
# ABOUTME: the hook strike lands and breaks his guard so a slash fells him; from a tree canopy S + I drops on a second monk.
extends SceneTree

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const MonkScene := preload("res://scenes/temple_monk.tscn")
const TreeScene := preload("res://scenes/hook_tree.tscn")
## Chapter 4, whose foe pace monk A takes, as he would in its levels.
const ChapterFour := preload("res://resources/chapter_4.tres")
const MAX_FRAMES := 1500
const FLOOR_TOP := 700.0
const ON_FLOOR_Y := FLOOR_TOP - 16.0
const FLOOR_WIDTH := 1400.0
const START_X := 300.0
const MONK_A_X := 500.0
const TREE_X := 1000.0
## Monk B patrols under the canopy's branch-side edge.
const MONK_B_X := 1040.0
## Hopmaru walks on until he is this close to monk A, in slashing reach.
const SLASH_GAP := 60.0
## Frames between slash presses once the guard is down.
const SLASH_EVERY := 12
## Frames a key is held for a tap.
const TAP_FRAMES := 2

enum Step { WAIT_AWARE, WALK_IN, CHECK_BLOCK, HOOK, CHECK_HOOK, FINISH_HIM, ON_CANOPY, DROP, CHECK_DROP }

var _step := Step.WAIT_AWARE
var _step_frames := 0
var _frame := 0
var _player: Player
var _monk_a: TempleMonk
var _monk_b: TempleMonk
var _tree: HookTree
var _finished := false
## Hopmaru's hearts as he fires the Hook at monk A: the stagger it causes keeps the glaive off him until he fells him.
var _hearts_at_hook := 0


func _initialize() -> void:
	var ground: Platform = PlatformScene.instantiate()
	ground.size = Vector2(FLOOR_WIDTH, 40.0)
	ground.position = Vector2(FLOOR_WIDTH / 2.0, FLOOR_TOP + 20.0)
	root.add_child(ground)
	_tree = TreeScene.instantiate()
	_tree.position = Vector2(TREE_X, FLOOR_TOP)
	root.add_child(_tree)
	_monk_a = MonkScene.instantiate()
	_monk_a.position = Vector2(MONK_A_X, ON_FLOOR_Y)
	# Paced before he enters the tree, so the brain his _ready builds takes the paced tuning.
	_monk_a.tuning = _monk_a.tuning.paced(ChapterFour.foe_pace)
	root.add_child(_monk_a)
	_monk_b = MonkScene.instantiate()
	_monk_b.position = Vector2(MONK_B_X, ON_FLOOR_Y)
	root.add_child(_monk_b)
	_player = PlayerScene.instantiate()
	_player.position = Vector2(START_X, ON_FLOOR_Y)
	root.add_child(_player)
	_player.learn_skill(&"hook")


func _physics_process(_delta: float) -> bool:
	if _finished:
		return true
	_frame += 1
	_step_frames += 1
	if _frame > MAX_FRAMES:
		return _fail("timed out in step %s" % Step.keys()[_step])
	match _step:
		Step.WAIT_AWARE:
			if _frame >= 5:
				_press(KEY_D, true)
				_go(Step.WALK_IN)
		Step.WALK_IN:
			if _monk_a.global_position.x - _player.global_position.x <= SLASH_GAP:
				_press(KEY_D, false)
				if not _monk_a.is_guarded():
					return _fail("monk A should have his guard up once Hopmaru is in his view")
				_press(KEY_J, true)
				_go(Step.CHECK_BLOCK)
		Step.CHECK_BLOCK:
			if _step_frames == TAP_FRAMES:
				_press(KEY_J, false)
			if _step_frames >= 6:
				if _monk_a.health.hp != 4:
					return _fail("a slash from his front should do nothing, his hp is %d" % _monk_a.health.hp)
				if not _block_shown():
					return _fail("a slash on his guard should say BLOCK")
				_hearts_at_hook = _player.health.hp
				_press(KEY_I, true)
				_go(Step.HOOK)
		Step.HOOK:
			if _step_frames == TAP_FRAMES:
				_press(KEY_I, false)
				_go(Step.CHECK_HOOK)
		Step.CHECK_HOOK:
			if _monk_a.health.hp < 4:
				if _monk_a.health.hp != 2:
					return _fail("the hook strike should land for 2, his hp is %d" % _monk_a.health.hp)
				if _monk_a.is_guarded():
					return _fail("the hook strike should break his guard")
				_press(KEY_D, true)
				_go(Step.FINISH_HIM)
			elif _step_frames > 60:
				return _fail("the hook never struck him")
		Step.FINISH_HIM:
			if _monk_a.health.is_dead():
				_press(KEY_D, false)
				_press(KEY_J, false)
				if _player.health.hp != _hearts_at_hook:
					return _fail("the hook should stagger monk A, but his glaive cost Hopmaru %d heart(s)"
						% (_hearts_at_hook - _player.health.hp))
				_player.respawn_at(Vector2(_tree.global_position.x + 40.0, _tree.canopy_top() - 20.0))
				_go(Step.ON_CANOPY)
			elif _step_frames % SLASH_EVERY == 0:
				_press(KEY_J, true)
			elif _step_frames % SLASH_EVERY == TAP_FRAMES:
				_press(KEY_J, false)
			if _step_frames > 120:
				return _fail("a slash right after the hook should fell him (hp %d)" % _monk_a.health.hp)
		Step.ON_CANOPY:
			if _step_frames >= 30:
				if not _player.is_on_floor():
					return _fail("Hopmaru should be standing on the canopy")
				if _monk_b.health.hp != 4 or not _monk_b.is_unaware():
					return _fail("monk B should be unaware and unhurt below the canopy")
				_player.respawn_at(Vector2(_monk_b.global_position.x, _tree.canopy_top() - 20.0))
				_go(Step.DROP)
		Step.DROP:
			if _step_frames >= 20:
				_press(KEY_S, true)
				_press(KEY_I, true)
				_go(Step.CHECK_DROP)
		Step.CHECK_DROP:
			if _step_frames == TAP_FRAMES:
				_press(KEY_I, false)
				_press(KEY_S, false)
			if _monk_b.health.is_dead():
				print("E2E PASS: a slash from the monk's front said BLOCK; the hook struck him, broke his guard and staggered him,"
					+ " and a slash felled him with no heart lost; S + I from the canopy dropped on the second monk for a sneak hook")
				return _finish(0)
			if _step_frames > 90:
				return _fail("S + I from the canopy should fell the unaware monk in one hook (hp %d)" % _monk_b.health.hp)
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


func _finish(code: int) -> bool:
	_finished = true
	quit(code)
	return true
