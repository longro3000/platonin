# ABOUTME: Integration tests for chapter 2's boss level (2-5 Moon Over the Roofs): eaves and moving roofs Hopmaru can
# ABOUTME: climb, the gates and intro, Tsukikage waiting on his roof, the camera framing the arena, defeat and rage.
extends GutTest

const BOSS_LEVEL := "res://scenes/levels/level_2_5.tscn"
## Height of Hopmaru's jump (a held jump peaks around 105px), and how far a running jump carries him.
const JUMP_CLEARANCE := 100.0
const JUMP_REACH := 160.0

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
	for group in ["damage_numbers", "hit_sparks", "tile_drops", "thrown_stars"]:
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


func _boss(of: Level = level) -> RoofStalker:
	return _arena(of).boss() as RoofStalker


func _enter_arena(of: Level = level) -> void:
	of.player.respawn_at(Vector2(_arena(of).trigger_x + 40.0, of.spawn_point.global_position.y))
	await wait_physics_frames(3)


func _skip_intro(of: Level = level) -> void:
	await wait_seconds(_arena(of).intro_time + 0.2)


func _hud(path: String, of: Level = level) -> Node:
	return of.get_node("HUD/%s" % path)


func _platform(name: String) -> Platform:
	return level.get_node(name)


func _top(platform: Platform) -> float:
	return platform.position.y - platform.size.y / 2.0


# --- the level ---

func test_it_is_chapter_two_s_last_level_and_its_boss_level() -> void:
	var chapter: Chapter = load("res://resources/chapter_2.tres")
	assert_eq(chapter.levels[-1], BOSS_LEVEL)
	assert_true(chapter.is_boss(BOSS_LEVEL))
	assert_eq(_boss().tuning.display_name, "Tsukikage")
	assert_eq(level.level_label.text, "2-5  Moon Over the Roofs")


func test_the_way_in_is_open_and_the_way_out_is_shut() -> void:
	assert_false(_arena().is_closed(_arena().entry_gate()))
	assert_true(_arena().is_closed(_arena().exit_gate()))
	assert_lt(level.spawn_point.global_position.x, _arena().trigger_x)
	assert_gt(level.goal.global_position.x, _arena().exit_gate().global_position.x, "the goal waits behind the exit gate")


func test_eaves_stand_a_jump_above_the_street_and_roofs_a_jump_above_those() -> void:
	var street := _top(_platform("Street"))
	for eave in ["EaveLeft", "EaveRight"]:
		var rise := street - _top(_platform(eave))
		assert_between(rise, 60.0, JUMP_CLEARANCE, eave)
	var low := ["RoofLeft", "RoofRight"]
	for roof in low:
		assert_almost_eq(street - _top(_platform(roof)), 180.0, 0.5, roof + " is 180px up")
		assert_lte(_top(_platform("EaveLeft")) - _top(_platform(roof)), JUMP_CLEARANCE, roof + " is a jump above the eaves")
	assert_lte(_top(_platform("RoofLeft")) - _top(_platform("RoofMiddle")), JUMP_CLEARANCE, "the middle roof is a jump above the others")


func test_each_eave_comes_within_a_jump_of_its_roof() -> void:
	var left_eave := _platform("EaveLeft")
	var left_roof := _platform("RoofLeft")
	assert_lte((left_roof.position.x - left_roof.size.x / 2.0) - (left_eave.position.x + left_eave.size.x / 2.0), JUMP_REACH)
	var right_eave := _platform("EaveRight")
	var right_roof := _platform("RoofRight")
	var nearest := right_roof.position.x + right_roof.travel.x + right_roof.size.x / 2.0
	assert_lte((right_eave.position.x - right_eave.size.x / 2.0) - nearest, JUMP_REACH)


func test_the_roofs_stay_inside_the_arena() -> void:
	var left := _arena().entry_gate().world_rect().end.x
	var right := _arena().exit_gate().world_rect().position.x
	for roof in ["RoofLeft", "RoofMiddle", "RoofRight"]:
		var platform := _platform(roof)
		assert_gt(platform.position.x - platform.size.x / 2.0, left, roof)
		assert_lt(platform.position.x + platform.travel.x + platform.size.x / 2.0, right, roof)


# --- the fight ---

func test_the_intro_shows_tsukikage_waiting_on_his_roof() -> void:
	await _enter_arena()
	await wait_seconds(0.5)
	assert_true(_arena().is_closed(_arena().entry_gate()))
	assert_true(_hud("BossCard").visible)
	assert_string_contains(_hud("BossCard/Name").text, "Tsukikage")
	assert_string_contains(_hud("BossCard/Epithet").text, "Shadow of the Moonlit Roofs")
	assert_eq(_boss().brain.state, StalkerBrain.State.WAITING)
	var roof := _platform("RoofMiddle")
	assert_almost_eq(_boss().global_position.x, roof.global_position.x, 3.0, "perched on the middle roof")
	assert_lt(_boss().global_position.y, _top(roof))


func test_after_the_intro_the_fight_begins_and_the_camera_frames_the_arena() -> void:
	await _enter_arena()
	await _skip_intro()
	assert_ne(_boss().brain.state, StalkerBrain.State.WAITING)
	var camera: Camera2D = level.player.get_node("Camera2D")
	assert_true(camera.is_current())
	assert_eq(camera.limit_left, int(_arena().entry_gate().world_rect().position.x))
	assert_eq(camera.limit_right, int(_arena().exit_gate().world_rect().end.x))
	var view := get_viewport().get_visible_rect().size / camera.zoom
	assert_gte(view.x, float(camera.limit_right - camera.limit_left), "the whole arena fits on one screen")
	assert_lte(float(camera.limit_bottom - camera.limit_top), view.y + 0.5, "roofs and street both show")


func test_defeat_teaches_the_dive_strike_and_opens_the_exit() -> void:
	await _enter_arena()
	await _skip_intro()
	assert_eq(_boss().tuning.skill, &"dive_strike")
	_boss().take_hit(_boss().health.hp, 1.0)
	await wait_seconds(2.0)
	assert_true(Progress.progress.knows_skill(&"dive_strike"))
	var card: Control = _hud("SkillCard")
	assert_true(card.visible)
	assert_string_contains(card.get_node("Title").text, "Dive Strike")
	assert_eq((card.get_node("Demo") as SkillDemo).skill(), &"dive_strike", "the card shows the dive strike")
	await wait_seconds(_arena().skill_card_time + 1.0)
	assert_false(_arena().is_closed(_arena().exit_gate()))


# --- lost runs ---

func test_a_lost_run_makes_tsukikage_tougher() -> void:
	level.player.take_hit(level.player.health.max_hp, 1.0)
	await wait_physics_frames(3)
	assert_not_null(fresh)
	assert_eq(Progress.progress.extra_foes(BOSS_LEVEL), 1)
	assert_gt(_boss(fresh).health.max_hp, 20)
	assert_eq(fresh.notice_label.text, "Run lost - Tsukikage grows stronger")
