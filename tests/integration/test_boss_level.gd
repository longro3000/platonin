# ABOUTME: Integration tests for chapter 1's boss level (1-6 Dusk Gate): gates that shut Hopmaru in, the intro (skipped
# ABOUTME: on a replay), the boss bar, the defeat moment, the skill he teaches (and its card), and rage from lost runs.
extends GutTest

const BOSS_LEVEL := "res://scenes/levels/level_1_6.tscn"

var level: Level
var fresh: Level


func before_each() -> void:
	Progress.clear()
	Engine.time_scale = 1.0
	fresh = null
	level = await _open()


func after_each() -> void:
	for action in ["move_left", "move_right", "jump"]:
		Input.action_release(action)
	for node in [level, fresh]:
		if is_instance_valid(node):
			node.free()
	for group in ["damage_numbers", "hit_sparks", "shockwaves"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()
	Progress.clear()
	Engine.time_scale = 1.0


func _open() -> Level:
	var opened: Level = load(BOSS_LEVEL).instantiate()
	add_child(opened)
	opened.restarted.connect(func(next: Level) -> void: fresh = next)
	await wait_physics_frames(3)
	return opened


func _arena(of: Level = level) -> BossArena:
	return of.get_node("BossArena")


func _boss(of: Level = level) -> GateWarden:
	return _arena(of).boss() as GateWarden


## Puts Hopmaru just inside the arena, past the point that starts the fight.
func _enter_arena(of: Level = level) -> void:
	of.player.respawn_at(Vector2(_arena(of).trigger_x + 40.0, of.spawn_point.global_position.y))
	await wait_physics_frames(3)


func _skip_intro(of: Level = level) -> void:
	await wait_seconds(_arena(of).intro_time + 0.2)


func _hud(path: String, of: Level = level) -> Node:
	return of.get_node("HUD/%s" % path)


# --- the level ---

func test_it_is_chapter_one_s_last_level_and_its_boss_level() -> void:
	var chapter: Chapter = load("res://resources/chapter_1.tres")
	assert_eq(chapter.levels[-1], BOSS_LEVEL)
	assert_true(chapter.is_boss(BOSS_LEVEL))
	assert_false(chapter.is_boss(chapter.levels[0]))
	assert_eq(_boss().tuning.display_name, "Gate Warden")
	assert_eq(level.level_label.text, "1-6  Dusk Gate")


func test_the_way_in_is_open_and_the_way_out_is_shut() -> void:
	assert_false(_arena().is_closed(_arena().entry_gate()))
	assert_true(_arena().is_closed(_arena().exit_gate()))
	assert_lt(level.spawn_point.global_position.x, _arena().trigger_x)
	assert_lt(_arena().trigger_x, _boss().global_position.x)
	assert_gt(level.goal.global_position.x, _arena().exit_gate().global_position.x, "the goal waits behind the exit gate")


func test_walking_in_from_the_spawn_starts_the_fight() -> void:
	Input.action_press("move_right")
	var t := 0.0
	while not _arena().has_started() and t < 6.0:
		await wait_physics_frames(1)
		t += 1.0 / 60.0
	Input.action_release("move_right")
	assert_true(_arena().has_started())


func test_entering_shuts_the_gate_behind_hopmaru() -> void:
	await _enter_arena()
	await wait_seconds(0.5)
	assert_true(_arena().is_closed(_arena().entry_gate()))
	await _skip_intro()
	level.player.respawn_at(Vector2(_arena().entry_gate().global_position.x + 60.0, level.spawn_point.global_position.y))
	Input.action_press("move_left")
	await wait_seconds(0.6)
	Input.action_release("move_left")
	assert_gt(level.player.global_position.x, _arena().entry_gate().global_position.x, "can't walk back out")


# --- intro ---

func test_the_intro_shows_the_boss_and_holds_hopmaru_still() -> void:
	await _enter_arena()
	var x := level.player.global_position.x
	Input.action_press("move_right")
	await wait_seconds(0.5)
	assert_almost_eq(level.player.global_position.x, x, 1.0, "no control during the intro")
	assert_true(_arena().get_node("IntroCamera").is_current())
	assert_true(_hud("BossCard").visible)
	assert_string_contains(_hud("BossCard/Name").text, "Gate Warden")
	assert_string_contains(_hud("BossCard/Epithet").text, "Keeper of the Dusk Gate")
	assert_eq(_boss().brain.state, WardenBrain.State.WAITING, "he waits for the intro")
	Input.action_release("move_right")


func test_after_the_intro_the_fight_begins() -> void:
	await _enter_arena()
	await _skip_intro()
	assert_false(_hud("BossCard").visible)
	assert_true(level.player.get_node("Camera2D").is_current())
	assert_ne(_boss().brain.state, WardenBrain.State.WAITING)
	var x := level.player.global_position.x
	Input.action_press("move_right")
	await wait_seconds(0.3)
	Input.action_release("move_right")
	assert_gt(level.player.global_position.x, x, "control is back")


func test_a_replay_skips_the_intro() -> void:
	level.restart()
	await wait_physics_frames(2)
	assert_not_null(fresh)
	await _enter_arena(fresh)
	assert_false(_hud("BossCard", fresh).visible)
	assert_ne(_boss(fresh).brain.state, WardenBrain.State.WAITING)


func _camera(of: Level = level) -> Camera2D:
	return of.player.get_node("Camera2D")


func test_during_the_fight_the_camera_frames_the_whole_arena() -> void:
	var level_left := _camera().limit_left
	var level_right := _camera().limit_right
	await _enter_arena()
	await _skip_intro()
	var left := _arena().entry_gate().world_rect().position.x
	var right := _arena().exit_gate().world_rect().end.x
	assert_eq(_camera().limit_left, int(left))
	assert_eq(_camera().limit_right, int(right))
	var view_width := get_viewport().get_visible_rect().size.x / _camera().zoom.x
	assert_gte(view_width, right - left - 1.0, "the whole arena fits on screen, so every wind-up can be seen")
	_boss().take_hit(999, _boss().facing())
	await wait_seconds(2.0)
	assert_eq(_camera().limit_left, level_left, "the level's camera limits come back after the fight")
	assert_eq(_camera().limit_right, level_right)


func test_an_arena_can_raise_the_camera_s_bottom_for_the_fight_and_gives_it_back_after() -> void:
	var level_bottom := _camera().limit_bottom
	_arena().fight_limit_bottom = 700
	await _enter_arena()
	await _skip_intro()
	assert_eq(_camera().limit_bottom, 700)
	_boss().take_hit(999, _boss().facing())
	await wait_seconds(2.0)
	assert_eq(_camera().limit_bottom, level_bottom)


func test_by_default_the_fight_keeps_the_level_s_camera_bottom() -> void:
	var level_bottom := _camera().limit_bottom
	await _enter_arena()
	await _skip_intro()
	assert_eq(_camera().limit_bottom, level_bottom)


# --- health bar ---

func test_the_boss_bar_appears_with_the_fight_and_follows_his_health() -> void:
	assert_false(_hud("BossBar").visible)
	await _enter_arena()
	await _skip_intro()
	var bar: BossBar = _hud("BossBar")
	assert_true(bar.visible)
	assert_string_contains(bar.get_node("Name").text, "Gate Warden")
	assert_eq(bar.fill(), 1.0)
	_boss().take_hit(4, _boss().facing())
	assert_almost_eq(bar.fill(), 20.0 / 24.0, 0.001)


func test_the_bar_marks_half_health_and_turns_red_in_phase_two() -> void:
	await _enter_arena()
	await _skip_intro()
	var bar: BossBar = _hud("BossBar")
	assert_eq(bar.phase_marks(), [0.5] as Array[float])
	var calm := bar.fill_color()
	_boss().take_hit(12, _boss().facing())
	assert_ne(bar.fill_color(), calm)


# --- defeat ---

func _defeat_boss() -> void:
	await _enter_arena()
	await _skip_intro()
	_boss().take_hit(999, _boss().facing())


func test_the_final_blow_plays_in_slow_motion_with_a_flash() -> void:
	await _defeat_boss()
	await wait_physics_frames(1)
	assert_lt(Engine.time_scale, 1.0)
	assert_true(_hud("Flash").visible)
	await wait_seconds(_arena().slow_motion_time * Engine.time_scale + 0.6)
	assert_eq(Engine.time_scale, 1.0, "back to normal speed")


func test_defeat_opens_the_exit_gate_and_hides_the_bar() -> void:
	await _defeat_boss()
	await wait_seconds(2.0)
	assert_false(_arena().is_closed(_arena().exit_gate()))
	assert_false(_hud("BossBar").visible)
	assert_true(_arena().is_cleared())


func test_after_the_defeat_the_goal_clears_the_chapter() -> void:
	await _defeat_boss()
	await wait_seconds(2.0)
	level.player.respawn_at(level.goal.global_position)
	await wait_physics_frames(5)
	assert_true(level.is_complete)
	assert_eq(level.complete_label.text, "Chapter complete!")
	assert_true(Progress.progress.is_cleared(BOSS_LEVEL))


func test_leaving_during_the_slow_motion_puts_time_back_to_normal() -> void:
	await _defeat_boss()
	await wait_physics_frames(1)
	level.free()
	assert_eq(Engine.time_scale, 1.0)


# --- the skill he teaches ---

func _card() -> Control:
	return _hud("SkillCard")


func test_beating_him_teaches_his_skill_and_saves_it_at_once() -> void:
	assert_eq(_boss().tuning.skill, &"spear_charge")
	assert_false(level.player.knows_skill(&"spear_charge"))
	await _defeat_boss()
	await wait_physics_frames(1)
	assert_true(Progress.progress.knows_skill(&"spear_charge"), "saved before the goal, so leaving early keeps it")
	assert_true(level.player.knows_skill(&"spear_charge"))


func test_after_the_slow_motion_a_card_shows_the_skill_with_a_demo() -> void:
	await _defeat_boss()
	assert_false(_card().visible, "not during the slow motion")
	await wait_seconds(_arena().slow_motion_time * _arena().slow_motion_scale + 0.1)
	assert_true(_card().visible)
	assert_string_contains(_card().get_node("Title").text, "Spear Charge")
	assert_string_contains(_card().get_node("HowTo").text, "Z then C")
	var demo: SkillDemo = _card().get_node("Demo")
	assert_true(demo.is_playing())
	assert_false(level.player.controls_enabled, "Hopmaru waits while the card is up")


func test_the_card_goes_away_and_control_comes_back() -> void:
	await _defeat_boss()
	await wait_seconds(_arena().slow_motion_time * _arena().slow_motion_scale + _arena().skill_card_time + 0.3)
	assert_false(_card().visible)
	assert_false((_card().get_node("Demo") as SkillDemo).is_playing())
	assert_true(level.player.controls_enabled)


func test_beating_him_again_shows_no_card() -> void:
	level.free()
	Progress.learn_skill(&"spear_charge")
	level = await _open()
	assert_true(level.player.knows_skill(&"spear_charge"), "a known skill comes with every level")
	await _defeat_boss()
	await wait_seconds(_arena().slow_motion_time * _arena().slow_motion_scale + 0.3)
	assert_false(_card().visible)
	assert_true(level.player.controls_enabled)


func test_every_level_teaches_the_skills_already_learned() -> void:
	Progress.learn_skill(&"spear_charge")
	var other: Level = load("res://scenes/main.tscn").instantiate()
	add_child(other)
	assert_true(other.player.knows_skill(&"spear_charge"))
	other.free()


# --- lost runs ---

func test_a_lost_run_makes_the_warden_tougher_and_says_so() -> void:
	level.player.take_hit(level.player.health.max_hp, 1.0)
	await wait_physics_frames(3)
	assert_not_null(fresh)
	assert_eq(Progress.progress.extra_foes(BOSS_LEVEL), 1)
	assert_eq(_boss(fresh).health.max_hp, 26)
	var label: Label = _hud("FoesLabel", fresh)
	assert_true(label.visible)
	assert_eq(label.text, "Gate Warden +10%")
	assert_eq(fresh.notice_label.text, "Run lost - the Gate Warden grows stronger")


func test_boss_rage_stops_at_its_cap() -> void:
	level.free()
	for i in 15:
		Progress.add_extra_foe(BOSS_LEVEL, 10)
	level = await _open()
	assert_eq(Progress.progress.extra_foes(BOSS_LEVEL), 10)
	assert_eq(_boss().health.max_hp, 48)


func test_the_map_key_still_leaves_mid_fight() -> void:
	await _enter_arena()
	await _skip_intro()
	var maps: Array[ChapterMap] = []
	level.left_for_map.connect(func(map: ChapterMap) -> void: maps.append(map))
	level.back_to_map()
	await wait_physics_frames(2)
	assert_eq(maps.size(), 1)
	maps[0].free()
	assert_eq(Engine.time_scale, 1.0)
