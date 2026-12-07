# ABOUTME: Integration tests for SkillDemo, the looping skill demo on the skill card: the spear charge through a tossed
# ABOUTME: dummy, the dive strike plunging onto it, or the Hook swinging from a ring; it only runs while playing.
extends GutTest

var demo: SkillDemo


func before_each() -> void:
	demo = SkillDemo.new()
	demo.size = Vector2(340, 110)
	add_child_autofree(demo)


## The demo's sprites in the order it makes them: Hopmaru, the spear, the dummy, the hook ring.
func _part(index: int) -> Sprite2D:
	return demo.get_child(index) as Sprite2D


func test_it_stands_still_until_played() -> void:
	var x := _part(0).position.x
	await wait_seconds(0.3)
	assert_false(demo.is_playing())
	assert_eq(_part(0).position.x, x)


func test_a_loop_charges_through_the_dummy_and_tosses_it_back() -> void:
	demo.play()
	var saw_spear := false
	var dummy_home := _part(2).position.x
	var tossed := false
	var passed := false
	var t := 0.0
	while t < SkillDemo.LOOP_TIME:
		await wait_physics_frames(1)
		t += 1.0 / 60.0
		saw_spear = saw_spear or _part(1).visible
		tossed = tossed or _part(2).position.x < dummy_home - 10.0
		passed = passed or _part(0).position.x > dummy_home
	assert_true(saw_spear, "the spear comes out")
	assert_true(tossed, "the dummy is tossed back")
	assert_true(passed, "Hopmaru ends up past the dummy")


func test_stopping_holds_the_demo() -> void:
	demo.play()
	await wait_seconds(0.2)
	demo.stop()
	var x := _part(0).position.x
	await wait_seconds(0.3)
	assert_eq(_part(0).position.x, x)


func test_it_shows_the_spear_charge_unless_told_otherwise() -> void:
	demo.play()
	assert_eq(demo.skill(), &"spear_charge")


func test_a_dive_strike_loop_leaps_over_the_dummy_and_plunges_onto_it() -> void:
	demo.play(&"dive_strike")
	assert_eq(demo.skill(), &"dive_strike")
	var ground_y := _part(0).position.y
	var dummy := _part(2)
	var highest := ground_y
	var above_dummy := false
	var flashed := false
	var saw_spear := false
	var t := 0.0
	while t < SkillDemo.LOOP_TIME:
		await wait_physics_frames(1)
		t += 1.0 / 60.0
		highest = minf(highest, _part(0).position.y)
		above_dummy = above_dummy or (absf(_part(0).position.x - dummy.position.x) < 4.0 and _part(0).position.y < dummy.position.y - 40.0)
		flashed = flashed or dummy.modulate.r > 1.5
		saw_spear = saw_spear or _part(1).visible
	assert_lt(highest, ground_y - 60.0, "Hopmaru leaps high")
	assert_true(above_dummy, "and comes down from right above the dummy")
	assert_true(flashed, "the dummy is struck")
	assert_false(saw_spear, "no spear in this demo")


func test_a_hook_loop_swings_from_a_ring_and_flies_off_past_it() -> void:
	demo.play(&"hook")
	var ring := _part(3)
	var ground_y := _part(0).position.y
	var start_x := _part(0).position.x
	var under_ring := false
	var highest := ground_y
	var furthest := start_x
	var t := 0.0
	while t < SkillDemo.LOOP_TIME:
		await wait_physics_frames(1)
		t += 1.0 / 60.0
		var hopmaru := _part(0).position
		under_ring = under_ring or (absf(hopmaru.x - ring.position.x) < 6.0 and hopmaru.y > ring.position.y + 30.0
			and hopmaru.y < ground_y)
		highest = minf(highest, hopmaru.y)
		furthest = maxf(furthest, hopmaru.x)
		assert_false(_part(2).visible, "no dummy in this demo")
		assert_false(_part(1).visible, "no spear in this demo")
	assert_true(ring.visible, "the ring is shown")
	assert_true(under_ring, "Hopmaru swings through under the ring, off the ground")
	assert_lt(highest, ground_y - 30.0, "and flies up off the swing")
	assert_gt(furthest, ring.position.x + 60.0, "landing past the ring")
