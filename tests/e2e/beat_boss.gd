# ABOUTME: End-to-end boss fight of a chapter (`-- 2`, `-- 3`, ..., else 1) with real key presses, at rage 3: the gate
# ABOUTME: shuts, the intro holds Hopmaru, the bot wins both phases, then his skill card (or a freed friend's) and the goal.
# The fight played is the chapter's boss, or the boss fight a second argument names by its level file (`-- 4 level_4_8`
# for the Super Guard); a named level that isn't one of the chapter's boss fights fails the run. The Super Guard's bot
# also checks his armor, and he frees Kasumi instead of teaching a skill: her card shows, no skill is learned, and she
# follows Hopmaru to the goal. Hopmaru knows every skill the earlier chapters' bosses teach.
extends SceneTree

const RouteBot := preload("res://tests/e2e/route_bot.gd")
const SuperGuardBot := preload("res://tests/e2e/super_guard_bot.gd")
const CAMPAIGN_PATH := "res://resources/campaign.tres"
const E2E_SAVE := "user://e2e_progress.cfg"
const RAGE := 3
const MAX_FRAMES := 9000
## He must win with at least this many hearts left.
const MIN_HEARTS := 3
## When the goal is reached, a freed Kasumi is at most this far from it: she follows half a second behind Hopmaru.
const KASUMI_NEAR := 160.0

var _progress: ProgressStore
## The boss-fight level played, and how the boss is named in a sentence.
var _boss_path: String
var _called: String
var _skill: StringName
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
var _saw_friend_card := false
var _defeated_at := -1
var _max_hp := 0
## How many skills Hopmaru knew before the fight (those of earlier chapters' bosses).
var _skills_known_before := 0


func _initialize() -> void:
	_progress = root.get_node("Progress")
	_progress.use_file(E2E_SAVE, true)
	var campaign: Campaign = load(CAMPAIGN_PATH)
	var args := OS.get_cmdline_user_args()
	var chapter: Chapter = campaign.chapters[(int(args[0]) if not args.is_empty() else 1) - 1]
	_boss_path = _fight_level(chapter, args[1] if args.size() > 1 else "")
	if _boss_path == "":
		return
	for earlier in campaign.chapters.slice(0, campaign.chapters.find(chapter)):
		if earlier.boss_level != "":
			_progress.learn_skill(_boss_skill(earlier.boss_level))
	for i in RAGE:
		_progress.add_extra_foe(_boss_path, 10)
	_skills_known_before = _progress.progress.skills().size()
	_level = load(_boss_path).instantiate()
	root.add_child(_level)
	current_scene = _level
	_bot = RouteBot.new(_level)
	_level.restarted.connect(func(_fresh: Level) -> void: _fail("lost the run against " + _called))
	_level.completed.connect(_on_completed)


## The chapter's boss fight named by its level file (e.g. "level_4_8"), or its boss level when none is named. Fails the
## run and returns "" when the name matches none of its boss fights, or none is named and the chapter has no boss yet.
func _fight_level(chapter: Chapter, named: String) -> String:
	if named == "":
		if chapter.boss_level == "":
			_fail("this chapter has no boss level yet: name one of its boss fights, e.g. `-- 4 level_4_8`")
		return chapter.boss_level
	for path in chapter.boss_fight_levels():
		if path.get_file().get_basename() == named:
			return path
	_fail("%s is not one of this chapter's boss fights %s" % [named, chapter.boss_fight_levels()])
	return ""


func _physics_process(_delta: float) -> bool:
	if _finished:
		return true
	_frame += 1
	if _frame == 1:
		var tuning: BossTuning = _level.boss_arena.boss().tuning
		_called = tuning.called
		_skill = tuning.skill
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
	var card: Control = hud.get_node("SkillCard")
	if card.visible and not _level.player.controls_enabled:
		if (card.get_node("Title") as Label).text == "Kasumi joins you!":
			_saw_friend_card = true
		else:
			_saw_skill_card = true


func _on_completed() -> void:
	var checks := {
		"the intro held Hopmaru under the name card": _saw_intro,
		"the entry gate shut behind him": _saw_gate_shut,
		"the boss bar showed": _saw_bar,
		"the boss roared into phase two": _saw_phase_two,
		"the final blow played in slow motion": _saw_slow_motion,
		"the boss was beaten before the goal": _defeated_at > 0,
		"time runs normally again": Engine.time_scale == 1.0,
		"he is beaten with at least %d hearts left" % MIN_HEARTS: _level.player.health.hp >= MIN_HEARTS,
		"the level is saved as cleared": _progress.progress.is_cleared(_boss_path),
		"the HUD says chapter complete": _level.complete_label.text == "Chapter complete!",
	}
	if _skill != &"":
		checks["the skill card held Hopmaru while it showed"] = _saw_skill_card
		checks["his skill is learned and saved"] = _level.player.knows_skill(_skill) and _progress.progress.knows_skill(_skill)
	else:
		checks.merge(_friend_checks())
	var boss_bot := _bot.boss_bot()
	if boss_bot.has_method("checks"):
		checks.merge(boss_bot.checks())
	for check: String in checks:
		if not checks[check]:
			_fail("expected: " + check)
			return
	print("E2E PASS: beat %s (rage %d, %d hp) in %d frames with %d / %d hearts left" % [
		_called, RAGE, _max_hp, _defeated_at, _level.player.health.hp, _level.player.health.max_hp])
	if boss_bot is SuperGuardBot:
		var bot := boss_bot as SuperGuardBot
		print(("E2E the Super Guard fight: %d fight frames, %d Hook strikes, %d charges, %d crumbled, %d moves to an"
			+ " intact ledge after a phase-2 charge struck his; %s") % [
			bot.fight_frames, bot.strikes, bot.charges, bot.crumbles, bot.ledge_moves, bot.ledge_report()])
	_finish(0)


## A boss that teaches nothing frees the friend in his arena's cage instead: her card held Hopmaru, no skill was
## learned, and she followed him to the goal.
func _friend_checks() -> Dictionary:
	var kasumi := (_level.boss_arena.get_node("KasumiCage") as KasumiCage).kasumi()
	var near := kasumi.global_position.distance_to(_level.goal.global_position)
	print("E2E Kasumi is %.0f px from the goal as Hopmaru reaches it" % near)
	return {
		"the \"Kasumi joins you!\" card held Hopmaru while it showed": _saw_friend_card,
		"no skill was learned": _progress.progress.skills().size() == _skills_known_before,
		"Kasumi follows Hopmaru": kasumi.is_following(),
		"Kasumi followed him to the goal (within %.0f px of it)" % KASUMI_NEAR: near <= KASUMI_NEAR,
	}


## The skill the boss of a boss level teaches: the level is instantiated (not added to the tree) to read its boss's tuning.
func _boss_skill(boss_level: String) -> StringName:
	var level: Node = load(boss_level).instantiate()
	var skill := &""
	for boss: Boss in level.find_children("*", "Boss", true, false):
		skill = boss.tuning.skill
	level.free()
	return skill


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
