# ABOUTME: End-to-end boss fight on 1-6 with real key presses, at rage 3 from three earlier lost runs: the gate shuts, the
# ABOUTME: intro holds Hopmaru, the bot beats the Gate Warden in both phases, his skill card shows, the goal is reached.
extends SceneTree

const RouteBot := preload("res://tests/e2e/route_bot.gd")
const BOSS_PATH := "res://scenes/levels/level_1_6.tscn"
const E2E_SAVE := "user://e2e_progress.cfg"
const RAGE := 3
const MAX_FRAMES := 9000

var _progress: ProgressStore
var _level: Level
var _bot: RouteBot
var _frame := 0
var _finished := false
var _saw_intro := false
var _saw_gate_shut := false
var _saw_bar := false
var _saw_phase_two := false
var _saw_slow_motion := false
var _saw_skill_card := false
var _defeated_at := -1
var _max_hp := 0


func _initialize() -> void:
	_progress = root.get_node("Progress")
	_progress.use_file(E2E_SAVE, true)
	for i in RAGE:
		_progress.add_extra_foe(BOSS_PATH, 10)
	_level = load(BOSS_PATH).instantiate()
	root.add_child(_level)
	current_scene = _level
	_bot = RouteBot.new(_level)
	_level.restarted.connect(func(_fresh: Level) -> void: _fail("lost the run against the Gate Warden"))
	_level.completed.connect(_on_completed)


func _physics_process(_delta: float) -> bool:
	if _finished:
		return true
	_frame += 1
	if _frame == 1:
		_watch_boss(_level.boss_arena.boss())
	if _frame > MAX_FRAMES:
		_fail("timed out at x=%.0f, boss hp %s" % [_level.player.global_position.x, _boss_hp()])
		return true
	_watch()
	_bot.step()
	return false


func _watch_boss(boss: Boss) -> void:
	_max_hp = boss.health.max_hp
	boss.phase_changed.connect(func(_phase: int) -> void: _saw_phase_two = true)
	boss.defeated.connect(func() -> void: _defeated_at = _frame)


func _watch() -> void:
	var arena := _level.boss_arena
	var hud := _level.get_node("HUD")
	if hud.get_node("BossCard").visible and not _level.player.controls_enabled:
		_saw_intro = true
	if arena.has_started() and arena.is_closed(arena.entry_gate()):
		_saw_gate_shut = true
	if hud.get_node("BossBar").visible:
		_saw_bar = true
	if Engine.time_scale < 1.0:
		_saw_slow_motion = true
	if hud.get_node("SkillCard").visible and not _level.player.controls_enabled:
		_saw_skill_card = true


func _on_completed() -> void:
	var checks := {
		"the intro held Hopmaru under the name card": _saw_intro,
		"the entry gate shut behind him": _saw_gate_shut,
		"the boss bar showed": _saw_bar,
		"the Warden roared into phase two": _saw_phase_two,
		"the final blow played in slow motion": _saw_slow_motion,
		"the Warden was beaten before the goal": _defeated_at > 0,
		"time runs normally again": Engine.time_scale == 1.0,
		"the skill card held Hopmaru while it showed": _saw_skill_card,
		"the spear charge is learned and saved": _level.player.knows_skill(&"spear_charge") \
			and _progress.progress.knows_skill(&"spear_charge"),
		"the level is saved as cleared": _progress.progress.is_cleared(BOSS_PATH),
		"the HUD says chapter complete": _level.complete_label.text == "Chapter complete!",
	}
	for check: String in checks:
		if not checks[check]:
			_fail("expected: " + check)
			return
	print("E2E PASS: beat the Gate Warden (rage %d, %d hp) in %d frames with %d / %d hearts left" % [
		RAGE, _max_hp, _defeated_at, _level.player.health.hp, _level.player.health.max_hp])
	_finish(0)


func _boss_hp() -> String:
	var boss := _level.boss_arena.boss()
	return str(boss.health.hp) if is_instance_valid(boss) else "gone"


func _fail(reason: String) -> void:
	if _finished:
		return
	printerr("E2E FAIL: " + reason)
	_finish(1)


func _finish(code: int) -> void:
	_finished = true
	_progress.clear()
	Engine.time_scale = 1.0
	quit(code)
