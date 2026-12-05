# ABOUTME: Integration tests for SkillDemo, the looping spear charge demo on the skill card: Hopmaru charges with the
# ABOUTME: spear out through the dummy, which is tossed back, and the loop only runs while it is playing.
extends GutTest

var demo: SkillDemo


func before_each() -> void:
	demo = SkillDemo.new()
	demo.size = Vector2(340, 110)
	add_child_autofree(demo)


## The demo's sprites in the order it makes them: Hopmaru, the spear, the dummy.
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
