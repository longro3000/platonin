# ABOUTME: Integration tests for stone lanterns: one starts lit unless told, a katana slash, spin or dash slash lights
# ABOUTME: an unlit one for good (shuriken don't), and in a dark level only lit lanterns burn and glow, late ones too.
extends GutTest

const LanternScene := preload("res://scenes/stone_lantern.tscn")
const BrazierScene := preload("res://scenes/brazier.tscn")
const MainScene := preload("res://scenes/main.tscn")
const CourseScene := preload("res://tests/e2e/fixtures/lever_course.tscn")
const FLOOR_TOP := 700.0
const ON_FLOOR_Y := FLOOR_TOP - 16.0
## Where Hopmaru stands on the lever course: past its near gate (x 420), a shuriken's range short of its far lever
## (x 900).
const START_X := 500.0
const DARKNESS := 0.5


func after_each() -> void:
	for action in [&"slash", &"throw"]:
		Input.action_release(action)
	for group in ["damage_numbers", "hit_sparks", "shurikens"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()


func _lantern(lit: bool, parent: Node = null) -> StoneLantern:
	var lantern: StoneLantern = LanternScene.instantiate()
	lantern.lit = lit
	if parent:
		parent.add_child(lantern)
	else:
		add_child_autofree(lantern)
	return lantern


func _hurtbox(lantern: StoneLantern) -> Area2D:
	return lantern.get_node("Hurtbox") as Area2D


## A dark level holding one more lantern, placed before the level readies, lit or not.
func _dark_level_with(lit: bool) -> StoneLantern:
	var level: Level = MainScene.instantiate()
	level.darkness = DARKNESS
	var lantern: StoneLantern = LanternScene.instantiate()
	lantern.lit = lit
	level.add_child(lantern)
	add_child_autofree(level)
	return lantern


## True when the lantern ignores the level's darkness, as a burning lantern does.
func _unshaded(lantern: StoneLantern) -> bool:
	var material := lantern.material as CanvasItemMaterial
	return material != null and material.light_mode == CanvasItemMaterial.LIGHT_MODE_UNSHADED


func _tap(action: StringName) -> void:
	var down := InputEventAction.new()
	down.action = action
	down.pressed = true
	Input.parse_input_event(down)
	Input.flush_buffered_events()
	await wait_physics_frames(2)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()


## The lever course with Hopmaru standing on its floor between its near gate and far lever, and a lantern on the floor
## `ahead` px in front of him, with nothing else a shuriken could hit for the rest of its flight.
func _course_with_lantern(lit: bool, ahead: float) -> StoneLantern:
	var course: Level = CourseScene.instantiate()
	add_child_autofree(course)
	course.player.global_position = Vector2(START_X, ON_FLOOR_Y)
	var lantern := _lantern(lit, course)
	lantern.global_position = Vector2(START_X + ahead, FLOOR_TOP)
	await wait_physics_frames(10)
	return lantern


func test_a_lantern_starts_lit_unless_told() -> void:
	var lit := _lantern(true)
	var plain: StoneLantern = LanternScene.instantiate()
	add_child_autofree(plain)
	var unlit := _lantern(false)
	assert_true(plain.lit, "a lantern is lit unless told")
	assert_true(plain.is_lit())
	assert_eq(plain.animation, &"glow")
	assert_true(lit.is_lit())
	assert_false(unlit.is_lit())
	assert_eq(unlit.animation, &"unlit", "an unlit lantern shows cold stone")
	for lantern: StoneLantern in [plain, lit, unlit]:
		assert_true(lantern.is_in_group("lanterns"), "every lantern is in the group, lit or not")


func test_an_unlit_lantern_is_drawn_as_cold_stone_with_no_flame() -> void:
	var lantern := _lantern(false)
	var frames := lantern.sprite_frames
	assert_eq(frames.get_frame_count(&"unlit"), 1)
	var unlit := frames.get_frame_texture(&"unlit", 0)
	var lit := frames.get_frame_texture(&"glow", 0)
	assert_eq(unlit.get_size(), lit.get_size(), "the same size as a lit lantern")
	var image := unlit.get_image()
	var flame := [Color.html("f77622"), Color.html("ffcd75"), Color.html("fff4d6")]
	var flame_pixels := 0
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x, y)
			if pixel.a > 0.0 and flame.any(func(colour: Color) -> bool: return pixel.is_equal_approx(colour)):
				flame_pixels += 1
	assert_eq(flame_pixels, 0, "no flame burns in its window")


func test_its_hurtbox_is_on_the_hittable_layer_and_blocks_nothing() -> void:
	var lantern := _lantern(false)
	var hurtbox := _hurtbox(lantern)
	assert_eq(hurtbox.collision_layer, Combat.HITTABLE_LAYER, "on the layer Hopmaru's katana and shuriken hit")
	assert_eq(hurtbox.collision_mask, 0)
	assert_true(hurtbox.monitorable, "an unlit lantern can be struck")
	for child in lantern.get_children():
		assert_false(child is PhysicsBody2D, "%s must not block movement" % child.name)


func test_a_slash_lights_an_unlit_lantern() -> void:
	for kind in [&"slash", &"spin", &"dash_slash"]:
		var lantern := _lantern(false)
		watch_signals(lantern)
		Combat.melee_hit(_hurtbox(lantern), 1, 1.0, kind)
		assert_true(lantern.is_lit(), "a %s lights it" % kind)
		assert_eq(lantern.animation, &"glow", "a %s sets it flickering" % kind)
		assert_signal_emit_count(lantern, "lit_up", 1)


func test_other_strikes_do_not() -> void:
	for kind in [&"spear_charge", &"dive_strike", &"hook"]:
		var lantern := _lantern(false)
		watch_signals(lantern)
		Combat.melee_hit(_hurtbox(lantern), 1, 1.0, kind)
		assert_false(lantern.is_lit(), "a %s does not light it" % kind)
		assert_signal_not_emitted(lantern, "lit_up")


func test_hopmaru_s_katana_lights_one_in_front_of_him() -> void:
	var lantern: StoneLantern = await _course_with_lantern(false, 30.0)
	await _tap(&"slash")
	await wait_physics_frames(2)
	assert_true(lantern.is_lit(), "his slash lights it")


func test_a_shuriken_does_not() -> void:
	var lantern := _lantern(false)
	watch_signals(lantern)
	_hurtbox(lantern).take_hit(1, 1.0)
	assert_false(lantern.is_lit())
	assert_signal_not_emitted(lantern, "lit_up")
	assert_gt(get_tree().get_nodes_in_group("hit_sparks").size(), 0, "a shuriken clinks off it")


func test_a_thrown_shuriken_stops_at_an_unlit_lantern_and_leaves_it_dark() -> void:
	var lantern: StoneLantern = await _course_with_lantern(false, 100.0)
	await _tap(&"throw")
	await wait_seconds(0.25)
	assert_eq(get_tree().get_nodes_in_group("shurikens").size(), 0, "it clinks off the lantern")
	assert_false(lantern.is_lit())


func test_a_thrown_shuriken_flies_past_a_lit_lantern() -> void:
	var lantern: StoneLantern = await _course_with_lantern(true, 100.0)
	await _tap(&"throw")
	await wait_seconds(0.2)
	var stars := get_tree().get_nodes_in_group("shurikens")
	assert_eq(stars.size(), 1, "a lit lantern lets it by, as lanterns always have")
	if stars.size() == 1:
		assert_gt((stars[0] as Node2D).global_position.x, lantern.global_position.x)


func test_a_lit_lantern_in_a_dark_level_glows() -> void:
	var lantern := _dark_level_with(true)
	var glow := lantern.get_node("Glow") as PointLight2D
	assert_true(glow.enabled)
	assert_almost_eq(glow.energy, Level.GLOW_BASE + DARKNESS, 0.001)
	assert_eq(lantern.self_modulate, Level.LANTERN_BURN)


func test_an_unlit_one_does_not_glow_until_lit() -> void:
	var lantern := _dark_level_with(false)
	var glow := lantern.get_node("Glow") as PointLight2D
	assert_false(glow.enabled, "an unlit lantern casts no light")
	assert_eq(lantern.self_modulate, Color.WHITE, "nor burns")
	assert_false(_unshaded(lantern), "it dims with the dark around it")
	lantern.light()
	assert_true(glow.enabled, "lit, it glows like one that started lit")
	assert_almost_eq(glow.energy, Level.GLOW_BASE + DARKNESS, 0.001)
	assert_eq(lantern.self_modulate, Level.LANTERN_BURN)
	assert_true(_unshaded(lantern), "and shines through the dark")


func test_a_lantern_lit_in_a_bright_level_casts_no_extra_light() -> void:
	var level: Level = MainScene.instantiate()
	var lantern := _lantern(false, level)
	add_child_autofree(level)
	lantern.light()
	assert_false((lantern.get_node("Glow") as PointLight2D).enabled, "a lit level keeps its look")
	assert_eq(lantern.self_modulate, Color.WHITE)


func test_lighting_is_not_undone_by_more_hits() -> void:
	var lantern := _lantern(false)
	watch_signals(lantern)
	var hurtbox := _hurtbox(lantern)
	Combat.melee_hit(hurtbox, 1, 1.0, &"slash")
	for kind in [&"slash", &"spin", &"dash_slash", &"spear_charge", &"dive_strike"]:
		Combat.melee_hit(hurtbox, 1, 1.0, kind)
	hurtbox.take_hit(1, 1.0)
	lantern.light()
	assert_true(lantern.is_lit())
	assert_eq(lantern.animation, &"glow")
	assert_signal_emit_count(lantern, "lit_up", 1, "it lights once, on the unlit to lit change")


func test_a_brazier_always_burns() -> void:
	var brazier: AnimatedSprite2D = BrazierScene.instantiate()
	add_child_autofree(brazier)
	assert_true(brazier.is_in_group("lanterns"))
	assert_true(brazier.is_lit(), "every light in the lanterns group answers is_lit")
