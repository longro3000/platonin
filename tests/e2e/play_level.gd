# ABOUTME: End-to-end test: boots the real main scene, Kasumi freed, and lets RouteBot play it with real input events to the goal.
# ABOUTME: Run with `godot --headless --fixed-fps 60 -s res://tests/e2e/play_level.gd [-- pad]`; `pad` plays with pad events only. Exits 0 on success, 1 on failure.
extends SceneTree

const RouteBot := preload("res://tests/e2e/route_bot.gd")
const MAX_FRAMES := 3000
## Each enemy must walk at least this far from its post during the run.
const MIN_ENEMY_TRAVEL := 20.0
## Player body 32x32 and enemy body 28x32: closer than this on both axes means overlapping (1px slack).
const OVERLAP_X := 29.0
const OVERLAP_Y := 31.0
## The moving high ledge must carry the player at least this far.
const MIN_RIDE := 40.0
## The lift must carry the player at least this far up.
const MIN_LIFT := 60.0
## Extra pass-through frames allowed per hit, for walking out of an enemy after the window ends.
const PASS_THROUGH_SLACK_FRAMES := 30
## At the goal Kasumi, half a second behind on his trail, is at most this far from Hopmaru.
const KASUMI_REACH := 200.0

var _level: Level
var _bot: RouteBot
var _frame := 0
var _enemies_defeated := 0
var _enemy_total := 0
## Enemy name -> [post x, furthest distance walked from it].
var _enemy_travel := {}
## Frames on which the player stood inside a living enemy while it should have blocked him.
var _overlap_frames := 0
## Frames on which the player was passing through enemies after a hit.
var _pass_through_frames := 0
## Hits the player took during the run.
var _hits := 0
## How far the moving ledge carried the player.
var _ridden := 0.0
var _ledge_last_x := 0.0
## How far the lift carried the player up.
var _lifted := 0.0
var _lift_last_y := 0.0
var _gate_crate_smashed := false
var _finished := false


func _initialize() -> void:
	# Clearing a level saves progress: keep it out of the player's save file.
	var progress := root.get_node("Progress") as ProgressStore
	progress.use_file("user://e2e_progress.cfg", true)
	# A save in which Kasumi is already freed, so she follows Hopmaru through the level.
	progress.mark_cleared(Kasumi.FREED_BY)
	_level = load("res://scenes/main.tscn").instantiate()
	root.add_child(_level)
	_level.completed.connect(_on_completed)
	_level.respawned.connect(_on_respawned)
	_level.restarted.connect(func(_fresh: Level) -> void: _fail("lost the run at frame %d" % _frame))
	RouteBot.use_pad = "pad" in OS.get_cmdline_user_args()
	_bot = RouteBot.new(_level)


## Nodes run _ready after _initialize (no groups, no @onready player yet), so they are watched on the first frame.
func _watch_enemies() -> void:
	_level.player.health_changed.connect(_on_health_changed)
	_level.get_node("GateCrate").broken.connect(func() -> void: _gate_crate_smashed = true)
	_lift_last_y = _level.get_node("Lift").global_position.y
	for enemy in LevelFoes.enemies(self):
		_enemy_total += 1
		_enemy_travel[enemy.name] = [enemy.global_position.x, 0.0]
		enemy.defeated.connect(func() -> void: _enemies_defeated += 1)


func _track_enemy_travel() -> void:
	for enemy in LevelFoes.enemies(self):
		var travel: Array = _enemy_travel[enemy.name]
		travel[1] = maxf(travel[1], absf(enemy.global_position.x - travel[0]))


func _track_ride() -> void:
	var ledge: Platform = _level.get_node("LedgeHigh")
	var player := _level.player
	if player.is_on_floor() and player.standing_on() == ledge:
		_ridden += absf(ledge.global_position.x - _ledge_last_x)
	_ledge_last_x = ledge.global_position.x
	var lift: Platform = _level.get_node("Lift")
	if player.is_on_floor() and player.standing_on() == lift:
		_lifted += maxf(_lift_last_y - lift.global_position.y, 0.0)
	_lift_last_y = lift.global_position.y


func _on_health_changed(hp: int, max_hp: int) -> void:
	if hp < max_hp:
		_hits += 1


func _check_enemy_overlap() -> void:
	var player := _level.player
	if player.passes_through_enemies():
		_pass_through_frames += 1
		return
	for enemy in LevelFoes.enemies(self):
		if enemy.health.is_dead():
			continue
		var offset := enemy.global_position - player.global_position
		if absf(offset.x) < OVERLAP_X and absf(offset.y) < OVERLAP_Y:
			_overlap_frames += 1


func _physics_process(_delta: float) -> bool:
	if _finished:
		return true
	if _frame == 0:
		_watch_enemies()
	_frame += 1
	if _frame > MAX_FRAMES:
		_fail("timed out after %d frames at x=%.0f" % [MAX_FRAMES, _level.player.global_position.x])
		return true
	_track_enemy_travel()
	_track_ride()
	_check_enemy_overlap()
	_bot.step()
	return false


func _on_completed() -> void:
	var throw_target: TrainingDummy = _level.get_node("DummyThrowTarget")
	var slash_target: TrainingDummy = _level.get_node("DummySlashTarget")
	if throw_target.hits_taken == 0:
		_fail("reached the goal but the shuriken never hit DummyThrowTarget")
		return
	if slash_target.hits_taken == 0:
		_fail("reached the goal but the katana never hit DummySlashTarget")
		return
	if _enemy_total == 0 or _enemies_defeated < _enemy_total:
		var alive := LevelFoes.enemies(self).map(func(e: Enemy) -> String: return "%s(hp %d)" % [e.name, e.health.hp])
		_fail("reached the goal with only %d of %d enemies defeated; alive: %s" % [_enemies_defeated, _enemy_total, alive])
		return
	var still := _enemy_travel.keys().filter(func(n: String) -> bool: return _enemy_travel[n][1] < MIN_ENEMY_TRAVEL)
	if not still.is_empty():
		_fail("enemies never walked from their posts: %s" % [still])
		return
	if _overlap_frames > 0:
		_fail("player stood inside a solid enemy on %d frames" % _overlap_frames)
		return
	var window_frames := roundi(_level.player.combat.pass_through_time * 60.0)
	var allowed := _hits * (window_frames + PASS_THROUGH_SLACK_FRAMES)
	if _pass_through_frames > allowed:
		_fail("player passed through enemies for %d frames but %d hit(s) allow only %d" % [_pass_through_frames, _hits, allowed])
		return
	if _ridden < MIN_RIDE:
		_fail("the moving ledge only carried the player %.0fpx" % _ridden)
		return
	if _lifted < MIN_LIFT:
		_fail("the lift only raised the player %.0fpx" % _lifted)
		return
	if not _gate_crate_smashed:
		_fail("reached the gate without smashing the crate in front of it")
		return
	if RouteBot.use_pad and root.get_node("Controls").device != ControlPrompts.Device.PAD:
		_fail("played with pad events but Controls never switched to the pad")
		return
	var kasumi := _level.kasumi()
	if kasumi == null or not kasumi.is_following():
		_fail("Kasumi is freed in this save but did not follow Hopmaru to the goal")
		return
	var kasumi_gap := kasumi.global_position.distance_to(_level.player.global_position)
	if kasumi_gap > KASUMI_REACH:
		_fail("Kasumi fell %.0fpx behind Hopmaru by the goal" % kasumi_gap)
		return
	var walked := ", ".join(_enemy_travel.keys().map(func(n: String) -> String: return "%s %.0fpx" % [n, _enemy_travel[n][1]]))
	var player: Player = _level.player
	print("E2E walked: " + walked)
	print("E2E rode the moving ledge %.0fpx, the lift up %.0fpx, smashed the gate crate" % [_ridden, _lifted])
	print("E2E solid enemies: 0 overlap frames; %d pass-through frames after %d hit(s)" % [_pass_through_frames, _hits])
	print("E2E Kasumi followed him to the goal, %.0fpx behind" % kasumi_gap)
	print("E2E PASS: level completed in %d frames; dummies hit=%d/%d; enemies defeated=%d; player hp=%d/%d" % [
		_frame, throw_target.hits_taken, slash_target.hits_taken, _enemies_defeated, player.health.hp, player.health.max_hp])
	_finished = true
	quit(0)


func _on_respawned() -> void:
	_fail("player died or fell into a pit at frame %d (x=%.0f)" % [_frame, _level.player.global_position.x])


func _fail(reason: String) -> void:
	printerr("E2E FAIL: " + reason)
	_finished = true
	quit(1)
