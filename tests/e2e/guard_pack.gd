# ABOUTME: End-to-end test of a prison guard pack with real keys: Hopmaru jumps over the front guard, Dive Strikes (S + J
# ABOUTME: in the air) into the middle, hurting the pack, then slashes all three down, keeping at least 3 of 5 hearts.
extends SceneTree

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const GuardScene := preload("res://scenes/prison_guard.tscn")
## Chapter 4, whose foe pace the guards take, as they would in its levels.
const ChapterFour := preload("res://resources/chapter_4.tres")
const MAX_FRAMES := 900
const FLOOR_TOP := 700.0
const ON_FLOOR_Y := FLOOR_TOP - 16.0
const FLOOR_WIDTH := 1600.0
const START_X := 300.0
const FRONT_X := 800.0
## Hopmaru jumps once the front guard is this close.
const JUMP_GAP := 80.0
## Frames the jump key is held, for a full-height jump.
const JUMP_HOLD := 20
## In the air, he dives once he is this close to the middle guard (horizontally).
const DIVE_GAP := 12.0
## Frames between slash presses once he has landed among them.
const SLASH_EVERY := 12
## Slashing reach: closer than this to a guard, he stops walking and slashes.
const SLASH_GAP := 40.0
## Frames a key is held for a tap.
const TAP_FRAMES := 2
## Hearts he must keep, of 5.
const MIN_HEARTS := 3

enum Step { WAIT, APPROACH, JUMP, DIVE, LANDING, SLASH_REST }

var _step := Step.WAIT
var _step_frames := 0
var _frame := 0
var _player: Player
var _guards: Array[PrisonGuard] = []
var _finished := false
## Whether the Dive Strike started (Hopmaru's dive_struck signal).
var _dived := false
## The pack's hp as the Dive Strike lands: it hurts the middle guard, and its burst the packmates beside him.
var _hps_after_dive := ""
## Slash hits on guards after the dive landed: a guard's hp going down while only J (and walking) is pressed. One
## slash can strike two guards standing side by side, so this counts hits, not presses.
var _slashes_landed := 0
## Each guard's hp last frame, to count slash hits.
var _last_hps: Array[int] = []


func _initialize() -> void:
	var ground: Platform = PlatformScene.instantiate()
	ground.size = Vector2(FLOOR_WIDTH, 40.0)
	ground.position = Vector2(FLOOR_WIDTH / 2.0, FLOOR_TOP + 20.0)
	root.add_child(ground)
	for i in 3:
		var guard: PrisonGuard = GuardScene.instantiate()
		guard.pack = &"A"
		guard.position = Vector2(FRONT_X + PrisonGuard.GUARD_SPACING * i, ON_FLOOR_Y)
		# Paced before he enters the tree, so the brain his _ready builds takes the paced tuning.
		guard.tuning = guard.tuning.paced(ChapterFour.foe_pace)
		root.add_child(guard)
		_guards.append(guard)
	_player = PlayerScene.instantiate()
	_player.position = Vector2(START_X, ON_FLOOR_Y)
	root.add_child(_player)
	_player.learn_skill(&"dive_strike")
	_player.dive_struck.connect(func() -> void: _dived = true)


func _physics_process(_delta: float) -> bool:
	if _finished:
		return true
	_frame += 1
	_step_frames += 1
	if _frame > MAX_FRAMES:
		return _fail("timed out in step %s (guards' hp %s)" % [Step.keys()[_step], _hps()])
	if _player.health.hp < MIN_HEARTS:
		return _fail("Hopmaru fell to %d heart(s) in step %s" % [_player.health.hp, Step.keys()[_step]])
	var front := _guards[0]
	var middle := _guards[1]
	match _step:
		Step.WAIT:
			if _frame >= 5:
				_press(KEY_D, true)
				_go(Step.APPROACH)
		Step.APPROACH:
			if front.global_position.x - _player.global_position.x <= JUMP_GAP:
				_press(KEY_SPACE, true)
				_go(Step.JUMP)
		Step.JUMP:
			if _step_frames == JUMP_HOLD:
				_press(KEY_SPACE, false)
			if _step_frames > 2 and _player.is_on_floor() and not _dived:
				return _fail("Hopmaru landed before reaching the middle guard (at x %.0f, middle at %.0f)"
					% [_player.global_position.x, middle.global_position.x])
			if not _player.is_on_floor() and middle.global_position.x - _player.global_position.x <= DIVE_GAP:
				if _player.global_position.x <= front.global_position.x:
					return _fail("Hopmaru should be past the front guard before diving")
				_press(KEY_SPACE, false)
				_press(KEY_D, false)
				_press(KEY_S, true)
				_press(KEY_J, true)
				_go(Step.DIVE)
		Step.DIVE:
			if _step_frames == TAP_FRAMES:
				_press(KEY_J, false)
				_press(KEY_S, false)
				if not _dived:
					return _fail("S + J in the air should start a Dive Strike")
				_go(Step.LANDING)
		Step.LANDING:
			if _player.is_on_floor():
				if middle.health.hp >= middle.health.max_hp:
					return _fail("the Dive Strike into the middle should hurt the middle guard (hp %d)" % middle.health.hp)
				if _living_guards() != 3:
					return _fail("the Dive Strike should hurt the pack, not fell it (hp %s)" % _hps())
				_hps_after_dive = _hps()
				_last_hps = _guard_hps()
				_go(Step.SLASH_REST)
			elif _step_frames > 60:
				return _fail("the Dive Strike never landed")
		Step.SLASH_REST:
			var hps := _guard_hps()
			for i in hps.size():
				if hps[i] < _last_hps[i]:
					_slashes_landed += 1
			_last_hps = hps
			var target := _nearest_living_guard()
			if target == null:
				_press(KEY_A, false)
				_press(KEY_D, false)
				_press(KEY_J, false)
				if _slashes_landed < 3:
					return _fail("each of the three guards should fall to slashes, but only %d slash hit(s) landed"
						% _slashes_landed)
				print("E2E PASS: guard pack - jumped over the front guard, Dive Struck into the middle (pack hp %s after it)"
					% _hps_after_dive + " and %d slash hits felled all three; Hopmaru kept %d of %d hearts"
					% [_slashes_landed, _player.health.hp, _player.health.max_hp])
				return _finish(0)
			_slash_at(target)
			if _step_frames > 300:
				return _fail("slashing should fell the rest of the pack (hp %s)" % _hps())
	return false


## Walks toward target until in slashing reach, facing him, then taps J every SLASH_EVERY frames.
func _slash_at(target: PrisonGuard) -> void:
	var dx := target.global_position.x - _player.global_position.x
	var toward := KEY_D if dx > 0.0 else KEY_A
	var away := KEY_A if dx > 0.0 else KEY_D
	_press(away, false)
	var facing_him := signf(dx) == _player.facing() or dx == 0.0
	if absf(dx) > SLASH_GAP or not facing_him:
		_press(toward, true)
	else:
		_press(toward, false)
	if _step_frames % SLASH_EVERY == 0:
		_press(KEY_J, true)
	elif _step_frames % SLASH_EVERY == TAP_FRAMES:
		_press(KEY_J, false)


## Each guard's hp, a freed guard counting 0.
func _guard_hps() -> Array[int]:
	var hps: Array[int] = []
	for guard in _guards:
		hps.append(guard.health.hp if is_instance_valid(guard) else 0)
	return hps


func _living_guards() -> int:
	return _guards.filter(func(guard: PrisonGuard) -> bool:
		return is_instance_valid(guard) and not guard.health.is_dead()).size()


func _nearest_living_guard() -> PrisonGuard:
	var best: PrisonGuard = null
	for guard in _guards:
		if not is_instance_valid(guard) or guard.health.is_dead():
			continue
		if best == null or absf(guard.global_position.x - _player.global_position.x) \
				< absf(best.global_position.x - _player.global_position.x):
			best = guard
	return best


func _hps() -> String:
	var hps: Array[String] = []
	for guard in _guards:
		hps.append("%d" % guard.health.hp if is_instance_valid(guard) else "gone")
	return ", ".join(hps)


func _go(next: Step) -> void:
	_step = next
	_step_frames = 0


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
